import 'package:remindam/src/sync/sync_server.dart';

/// In-memory server that follows the same rules as the SQL functions in
/// supabase/migrations (ownership, versions, idempotent entries, atomic
/// batches, a change sequence for pulls). Used to test the sync engine
/// without a network. The real rules are tested in tool/test_database.sh.
class FakeSyncServer implements SyncServer {
  FakeSyncServer({required this.accountId});

  /// The signed-in account, as auth.uid() would return it.
  String? accountId;

  final shops = <String, Map<String, Object?>>{};
  final shopOwner = <String, String>{};
  final customers = <String, Map<String, Object?>>{};
  final entries = <String, Map<String, Object?>>{};
  final seqOf = <String, int>{};
  final pushEntriesCalls = <List<String>>[];
  var _seq = 0;

  /// The next call (or the next call to [failOnly], when set) fails with
  /// this, after or instead of applying its changes.
  SyncFailure? failNext;
  String? failOnly;
  bool applyBeforeFailing = false;
  int? failPullAfterPages;
  int _pullPages = 0;

  T _maybeFail<T>(String call, T Function() apply) {
    final f = failNext;
    if (f == null || (failOnly != null && failOnly != call)) return apply();
    failNext = null;
    if (applyBeforeFailing) apply();
    throw f;
  }

  void _requireOwner(String shopId) {
    if (accountId == null) throw const SyncSignedOut();
    if (shopOwner[shopId] != accountId) {
      throw const SyncRejected('shop not found');
    }
  }

  @override
  Future<bool> pushShop(Map<String, Object?> shop) async =>
      _maybeFail('pushShop', () {
        if (accountId == null) throw const SyncSignedOut();
        final id = shop['id']! as String;
        final existing = shops[id];
        if (existing == null) {
          if (shopOwner.values.contains(accountId)) {
            throw const SyncAccountHasOtherBook();
          }
          shops[id] = _snake(shop);
          shopOwner[id] = accountId!;
          seqOf[id] = ++_seq;
          return true;
        }
        if (shopOwner[id] != accountId) {
          throw const SyncRejected('shop not found');
        }
        if ((shop['version']! as int) > (existing['version']! as int)) {
          shops[id] = _snake(shop);
          seqOf[id] = ++_seq;
          return true;
        }
        return false;
      });

  @override
  Future<bool> pushCustomer(Map<String, Object?> c) async =>
      _maybeFail('pushCustomer', () {
        final shopId = c['shopId']! as String;
        _requireOwner(shopId);
        final id = c['id']! as String;
        final existing = customers[id];
        if (existing != null && existing['shop_id'] != shopId) {
          throw const SyncRejected('customer not found');
        }
        if (existing == null ||
            (c['version']! as int) > (existing['version']! as int)) {
          customers[id] = _snake(c);
          seqOf[id] = ++_seq;
          return true;
        }
        return false;
      });

  @override
  Future<void> pushEntries(
    String shopId,
    List<Map<String, Object?>> batch,
  ) async => _maybeFail('pushEntries', () {
    _requireOwner(shopId);
    pushEntriesCalls.add([for (final e in batch) e['id']! as String]);
    // Validate the whole batch first: one transaction on the real server.
    final toInsert = <Map<String, Object?>>[];
    for (final e in batch) {
      final id = e['id']! as String;
      final existing = entries[id];
      if (existing != null) {
        if (existing['type'] != e['type'] ||
            existing['amount_kobo'] != e['amountKobo']) {
          throw const SyncRejected('entry id reused for a different entry');
        }
        continue;
      }
      final cust = customers[e['customerId']];
      if (cust == null || cust['shop_id'] != shopId) {
        throw const SyncRejected('customer not found');
      }
      toInsert.add({..._snake(e), 'shop_id': shopId});
    }
    for (final e in toInsert) {
      entries[e['id']! as String] = e;
      seqOf[e['id']! as String] = ++_seq;
    }
  });

  @override
  Future<PullPage> pullChanges(
    String shopId,
    int after, {
    int limit = 500,
  }) async {
    _requireOwner(shopId);
    _pullPages++;
    if (failPullAfterPages != null && _pullPages > failPullAfterPages!) {
      failPullAfterPages = null;
      throw const SyncOffline();
    }
    final rows =
        [
            for (final c in customers.values)
              if (c['shop_id'] == shopId) ('c', c),
            for (final e in entries.values)
              if (e['shop_id'] == shopId) ('e', e),
          ].where((r) => seqOf[r.$2['id']]! > after).toList()
          ..sort((a, b) => seqOf[a.$2['id']]!.compareTo(seqOf[b.$2['id']]!));
    final page = rows.take(limit).toList();
    // Like the SQL function: a page also carries the customers its entries
    // refer to, even when those customers changed later.
    final inPage = {
      for (final r in page)
        if (r.$1 == 'c') r.$2['id'],
    };
    final referenced = [
      for (final id in {
        for (final r in page)
          if (r.$1 == 'e') r.$2['customer_id'],
      })
        if (!inPage.contains(id)) customers[id]!,
    ];
    final cursor = page.isEmpty
        ? (seqOf[shopId]! > after ? seqOf[shopId]! : after)
        : seqOf[page.last.$2['id']]!;
    final shop = seqOf[shopId]! > after ? shops[shopId] : null;
    return PullPage(
      shop: shop,
      customers: [
        for (final r in page)
          if (r.$1 == 'c') r.$2,
        ...referenced,
      ],
      entries: [
        for (final r in page)
          if (r.$1 == 'e') r.$2,
      ],
      cursor: cursor,
      hasMore: rows.length > page.length,
    );
  }

  @override
  Future<Map<String, Object?>?> myShop() async => _maybeFail('myShop', () {
    if (accountId == null) throw const SyncSignedOut();
    for (final MapEntry(:key, :value) in shopOwner.entries) {
      if (value == accountId) return shops[key];
    }
    return null;
  });

  @override
  Future<void> createStatementLink(
    String customerId,
    List<int> tokenSha256, {
    required bool shareNotes,
  }) async {}

  @override
  Future<void> revokeStatementLinks(String customerId) async {}

  /// Customer balance as the server would report it.
  int balance(String customerId) => entries.values
      .where((e) => e['customer_id'] == customerId)
      .fold(0, (a, e) => a + (e['effect_kobo']! as int));

  static Map<String, Object?> _snake(Map<String, Object?> m) => {
    for (final MapEntry(:key, :value) in m.entries)
      key.replaceAllMapped(RegExp('[A-Z]'), (x) => '_${x[0]!.toLowerCase()}'):
          value,
  };
}

/// Wraps the fake server and forces small pull pages.
class SmallPagesServer implements SyncServer {
  SmallPagesServer(this.inner, this.limit);
  final FakeSyncServer inner;
  final int limit;

  @override
  Future<PullPage> pullChanges(String shopId, int after, {int limit = 500}) =>
      inner.pullChanges(shopId, after, limit: this.limit);
  @override
  Future<bool> pushShop(Map<String, Object?> shop) => inner.pushShop(shop);
  @override
  Future<bool> pushCustomer(Map<String, Object?> c) => inner.pushCustomer(c);
  @override
  Future<void> pushEntries(String shopId, List<Map<String, Object?>> e) =>
      inner.pushEntries(shopId, e);
  @override
  Future<Map<String, Object?>?> myShop() => inner.myShop();
  @override
  Future<void> createStatementLink(
    String c,
    List<int> h, {
    required bool shareNotes,
  }) => inner.createStatementLink(c, h, shareNotes: shareNotes);
  @override
  Future<void> revokeStatementLinks(String c) => inner.revokeStatementLinks(c);
}
