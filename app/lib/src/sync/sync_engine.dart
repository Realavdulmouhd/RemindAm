import 'package:drift/drift.dart';

import '../ledger/ledger_db.dart';
import 'sync_server.dart';

/// Keys in the local sync_state table.
abstract final class SyncKeys {
  static const cursor = 'pull_cursor';
  static const lastSyncedAt = 'last_synced_at';
}

/// Moves records between the phone and the cloud.
///
/// Rules:
/// - Local saves never wait for this. It reads the outbox written with each
///   save and deletes an outbox row only after the server accepted it.
/// - Parents before children: shop, then customers, then entries.
/// - Entries created together (a correction's reversal and replacement) are
///   always in the same request, so the server applies them in one
///   transaction.
/// - Pulls resume from a server cursor saved in the same local transaction
///   as the pulled rows, so an interrupted pull neither loses nor repeats
///   records.
/// - Nothing local is deleted on any failure.
class SyncEngine {
  SyncEngine(
    this._db,
    this._server, {
    this.batchSize = 200,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LedgerDb _db;
  final SyncServer _server;
  final int batchSize;
  final DateTime Function() _clock;

  /// One full sync for [accountId]. Throws a [SyncFailure] on a known
  /// problem; local records are unchanged in every case.
  Future<void> run(String accountId) async {
    final shop = await (_db.select(_db.shops)..limit(1)).getSingleOrNull();
    if (shop == null) return;
    await _bindAccount(shop, accountId);
    await _push(shop.id);
    await _pull(shop.id);
    await _setState(
      SyncKeys.lastSyncedAt,
      '${_clock().toUtc().millisecondsSinceEpoch}',
    );
  }

  /// Links a book to the first account that syncs it, but only after the
  /// server accepted the shop for that account. A book linked to another
  /// account is never synced under this one.
  Future<void> _bindAccount(ShopRow shop, String accountId) async {
    if (shop.ownerId == accountId) return;
    if (shop.ownerId != null) throw const SyncWrongAccount();
    await _server.pushShop(
      _shopJson(shop),
    ); // may throw SyncAccountHasOtherBook
    await (_db.update(_db.shops)..where((s) => s.id.equals(shop.id))).write(
      ShopsCompanion(ownerId: Value(accountId)),
    );
  }

  // ------------------------------------------------------------- push

  Future<void> _push(String shopId) async {
    final ops = await (_db.select(
      _db.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();
    if (ops.isEmpty) return;
    final maxSeq = ops.last.seq;

    if (ops.any((o) => o.kind == 'shop.upsert')) {
      final s = await (_db.select(
        _db.shops,
      )..where((x) => x.id.equals(shopId))).getSingle();
      await _server.pushShop(_shopJson(s));
      await _ack('shop.upsert', [shopId], maxSeq);
    }

    final customerIds = {
      for (final o in ops)
        if (o.kind == 'customer.upsert') o.entityId,
    };
    for (final id in customerIds) {
      final c = await (_db.select(
        _db.customers,
      )..where((x) => x.id.equals(id))).getSingleOrNull();
      if (c != null) await _server.pushCustomer(_customerJson(c));
      await _ack('customer.upsert', [id], maxSeq);
    }

    final entryIds = {
      for (final o in ops)
        if (o.kind == 'entry.insert') o.entityId,
    };
    if (entryIds.isEmpty) return;
    final entries =
        await (_db.select(_db.entries)
              ..where((e) => e.id.isIn(entryIds))
              ..orderBy([
                (e) => OrderingTerm.asc(e.createdAt),
                (e) => OrderingTerm.asc(e.id),
              ]))
            .get();
    for (final batch in batchEntries(entries, batchSize)) {
      await _server.pushEntries(shopId, [for (final e in batch) _entryJson(e)]);
      await _ack('entry.insert', [for (final e in batch) e.id], maxSeq);
    }
  }

  Future<void> _ack(String kind, List<String> ids, int maxSeq) =>
      (_db.delete(_db.outbox)..where(
            (o) =>
                o.kind.equals(kind) &
                o.entityId.isIn(ids) &
                o.seq.isSmallerOrEqualValue(maxSeq),
          ))
          .go();

  // ------------------------------------------------------------- pull

  Future<void> _pull(String shopId) async {
    var cursor = int.tryParse(await _getState(SyncKeys.cursor) ?? '') ?? 0;
    for (var page = 0; page < 10000; page++) {
      final p = await _server.pullChanges(shopId, cursor);
      await _db.transaction(() async {
        final pending = {
          for (final o in await _db.select(_db.outbox).get()) o.entityId,
        };
        final shop = p.shop;
        if (shop != null && !pending.contains(shopId)) await _applyShop(shop);
        for (final c in p.customers) {
          if (!pending.contains(c['id'])) await _applyCustomer(c);
        }
        for (final e in p.entries) {
          await _applyEntry(e);
        }
        await _setState(SyncKeys.cursor, '${p.cursor}');
      });
      cursor = p.cursor;
      if (!p.hasMore) return;
    }
  }

  Future<void> _applyShop(Map<String, Object?> s) async {
    final local = await (_db.select(
      _db.shops,
    )..where((x) => x.id.equals(s['id']! as String))).getSingle();
    if ((s['version']! as int) <= local.version) return;
    await (_db.update(_db.shops)..where((x) => x.id.equals(local.id))).write(
      ShopsCompanion(
        name: Value(s['name']! as String),
        phone: Value(s['phone'] as String?),
        updatedAt: Value(s['updated_at']! as int),
        version: Value(s['version']! as int),
      ),
    );
  }

  Future<void> _applyCustomer(Map<String, Object?> c) async {
    final id = c['id']! as String;
    final local = await (_db.select(
      _db.customers,
    )..where((x) => x.id.equals(id))).getSingleOrNull();
    final row = CustomersCompanion(
      id: Value(id),
      shopId: Value(c['shop_id']! as String),
      name: Value(c['name']! as String),
      phone: Value(c['phone'] as String?),
      createdAt: Value(c['created_at']! as int),
      updatedAt: Value(c['updated_at']! as int),
      version: Value(c['version']! as int),
      archivedAt: Value(c['archived_at'] as int?),
    );
    if (local == null) {
      await _db.into(_db.customers).insert(row);
    } else if ((c['version']! as int) > local.version) {
      await (_db.update(
        _db.customers,
      )..where((x) => x.id.equals(id))).write(row);
    }
  }

  /// Entries are immutable, so a pulled entry is either new or identical.
  Future<void> _applyEntry(Map<String, Object?> e) async {
    await _db
        .into(_db.entries)
        .insert(
          EntriesCompanion.insert(
            id: e['id']! as String,
            customerId: e['customer_id']! as String,
            type: e['type']! as String,
            amountKobo: e['amount_kobo']! as int,
            effectKobo: e['effect_kobo']! as int,
            note: Value(e['note'] as String?),
            recordedAt: e['recorded_at']! as int,
            createdAt: e['created_at']! as int,
            reversesEntryId: Value(e['reverses_entry_id'] as String?),
            correctsEntryId: Value(e['corrects_entry_id'] as String?),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  // ------------------------------------------------------------ state

  Future<String?> _getState(String key) async => (await (_db.select(
    _db.syncState,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setState(String key, String value) => _db
      .into(_db.syncState)
      .insertOnConflictUpdate(
        SyncStateCompanion.insert(key: key, value: value),
      );
}

/// Splits entries (already sorted by creation time) into batches of at most
/// [size], never separating entries with the same creation time: the
/// entries of one correction share it.
List<List<EntryRow>> batchEntries(List<EntryRow> entries, int size) {
  final batches = <List<EntryRow>>[];
  var current = <EntryRow>[];
  for (final e in entries) {
    final sameGroup =
        current.isNotEmpty && current.last.createdAt == e.createdAt;
    if (current.length >= size && !sameGroup) {
      batches.add(current);
      current = <EntryRow>[];
    }
    current.add(e);
  }
  if (current.isNotEmpty) batches.add(current);
  return batches;
}

Map<String, Object?> _shopJson(ShopRow s) => {
  'id': s.id,
  'name': s.name,
  'phone': s.phone,
  'createdAt': s.createdAt,
  'updatedAt': s.updatedAt,
  'version': s.version,
};

Map<String, Object?> _customerJson(CustomerRow c) => {
  'id': c.id,
  'shopId': c.shopId,
  'name': c.name,
  'phone': c.phone,
  'createdAt': c.createdAt,
  'updatedAt': c.updatedAt,
  'version': c.version,
  'archivedAt': c.archivedAt,
};

Map<String, Object?> _entryJson(EntryRow e) => {
  'id': e.id,
  'customerId': e.customerId,
  'type': e.type,
  'amountKobo': e.amountKobo,
  'effectKobo': e.effectKobo,
  'note': e.note,
  'recordedAt': e.recordedAt,
  'createdAt': e.createdAt,
  'reversesEntryId': e.reversesEntryId,
  'correctsEntryId': e.correctsEntryId,
};
