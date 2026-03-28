import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/backup/book_io.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/sync/sync_engine.dart';
import 'package:remindam/src/sync/sync_server.dart';

import '../support/fake_sync_server.dart';

const ownerA = 'owner-a';
const ownerB = 'owner-b';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late LedgerDb db;
  late LedgerRepository repo;
  late FakeSyncServer server;
  late SyncEngine engine;
  late String customer;

  setUp(() async {
    db = LedgerDb(NativeDatabase.memory());
    repo = LedgerRepository(db);
    server = FakeSyncServer(accountId: ownerA);
    engine = SyncEngine(db, server);
    await repo.createShop(name: 'Abdul SHOP');
    customer = await repo.createCustomer(
      name: 'Muhammad',
      phone: '0803 123 4567',
    );
    await repo.addEntry(
      id: 'e1',
      customerId: customer,
      type: EntryType.credit,
      amountKobo: 500000,
    );
  });
  tearDown(() => db.close());

  Future<int> pending() async => (await db.select(db.outbox).get()).length;
  Future<String?> owner() async =>
      (await db.select(db.shops).getSingle()).ownerId;

  test(
    'first sync links the book, uploads everything and clears the outbox',
    () async {
      await engine.run(ownerA);
      expect(await owner(), ownerA);
      expect(await pending(), 0);
      expect(server.balance(customer), 500000);
      final last = await (db.select(
        db.syncState,
      )..where((s) => s.key.equals(SyncKeys.lastSyncedAt))).getSingleOrNull();
      expect(last, isNotNull);
    },
  );

  test(
    'a lost response after the server applied entries does not double them',
    () async {
      // The server stores the entries, then the response never arrives.
      server
        ..failNext = const SyncOffline()
        ..failOnly = 'pushEntries'
        ..applyBeforeFailing = true;
      await expectLater(engine.run(ownerA), throwsA(isA<SyncFailure>()));
      expect(
        await pending(),
        greaterThan(0),
        reason: 'unacknowledged work stays queued',
      );
      await engine.run(ownerA);
      expect(server.balance(customer), 500000);
      expect(await pending(), 0);
    },
  );

  test(
    'network failure leaves every record and outbox row on the phone',
    () async {
      server.failNext = const SyncOffline();
      await expectLater(engine.run(ownerA), throwsA(isA<SyncOffline>()));
      expect(await pending(), 3);
      expect(await owner(), isNull);
      expect((await db.select(db.entries).get()).length, 1);
    },
  );

  test('an expired session stops sync without touching local data', () async {
    server.accountId = null;
    await expectLater(engine.run(ownerA), throwsA(isA<SyncSignedOut>()));
    expect(await pending(), 3);
  });

  test('a book linked to one account never syncs under another', () async {
    await engine.run(ownerA);
    await repo.addEntry(
      id: 'e2',
      customerId: customer,
      type: EntryType.paid,
      amountKobo: 1000,
    );
    server.accountId = ownerB;
    await expectLater(engine.run(ownerB), throwsA(isA<SyncWrongAccount>()));
    expect(
      await pending(),
      1,
      reason: 'the pending payment is kept for the right account',
    );
  });

  test('an account that already has another book is refused and the phone is not linked', () async {
    server.shops['other'] = {'id': 'other', 'name': 'Other', 'version': 1};
    server.shopOwner['other'] = ownerA;
    server.seqOf['other'] = 999;
    await expectLater(
      engine.run(ownerA),
      throwsA(isA<SyncAccountHasOtherBook>()),
    );
    expect(await owner(), isNull);
    expect(await pending(), 3);
  });

  test('a correction is never split across requests', () async {
    await engine.run(ownerA);
    final rev = await repo.correctEntry(
      originalId: 'e1',
      replacementKobo: 450000,
    );
    final small = SyncEngine(db, server, batchSize: 1);
    await small.run(ownerA);
    final call = server.pushEntriesCalls.last;
    expect(call, contains(rev));
    expect(call.length, 2, reason: 'reversal and replacement travel together');
    expect(server.balance(customer), 450000);
  });

  test(
    'an interrupted pull resumes from the saved cursor without duplicates',
    () async {
      await engine.run(ownerA);
      // Records that reached the cloud from this book's earlier phone.
      for (var i = 0; i < 5; i++) {
        final id = 'remote-$i';
        server.entries[id] = {
          'id': id,
          'shop_id': (await db.select(db.shops).getSingle()).id,
          'customer_id': customer,
          'type': 'credit',
          'amount_kobo': 100,
          'effect_kobo': 100,
          'note': null,
          'recorded_at': 1764500000000 + i,
          'created_at': 1764500000000 + i,
          'reverses_entry_id': null,
          'corrects_entry_id': null,
        };
        server.seqOf[id] = 1000 + i;
      }
      final pager = _SmallPages(server, 2);
      final paged = SyncEngine(db, pager);
      server.failPullAfterPages = 2;
      await expectLater(paged.run(ownerA), throwsA(isA<SyncOffline>()));
      final partial = (await db.select(db.entries).get()).length;
      expect(partial, greaterThan(1));
      expect(partial, lessThan(6));
      await paged.run(ownerA);
      expect((await db.select(db.entries).get()).length, 6);
      final balance = await repo.watchCustomer(customer).first;
      expect(balance!.balanceKobo, 500500);
    },
  );

  test('customer edits: the newer version wins on both sides', () async {
    await engine.run(ownerA);
    // A newer edit already on the server (version 3).
    server.customers[customer] = {
      ...server.customers[customer]!,
      'name': 'Muhammad Bello',
      'version': 3,
    };
    server.seqOf[customer] = 5000;
    await engine.run(ownerA);
    expect((await repo.watchCustomer(customer).first)!.name, 'Muhammad Bello');
    // A local edit becomes version 4 and wins on the server.
    await repo.updateCustomer(customer, name: 'Muhammad B.', phone: null);
    await engine.run(ownerA);
    expect(server.customers[customer]!['name'], 'Muhammad B.');
  });

  test('restoring an old export and reconnecting does not duplicate or roll back the cloud', () async {
    await repo.addEntry(
      id: 'e2',
      customerId: customer,
      type: EntryType.paid,
      amountKobo: 100000,
    );
    final oldExport = (await readBook(db))!;
    await engine.run(ownerA);
    await repo.addEntry(
      id: 'e3',
      customerId: customer,
      type: EntryType.credit,
      amountKobo: 70000,
    );
    await repo.updateCustomer(
      customer,
      name: 'Muhammad Bello',
      phone: '0803 123 4567',
    );
    await engine.run(ownerA);

    // A replacement phone restores the older export, then signs in.
    final phone2 = LedgerDb(NativeDatabase.memory());
    addTearDown(phone2.close);
    final linkedOld = oldExport; // owner was not yet set when exported
    await writeBook(phone2, linkedOld);
    await SyncEngine(phone2, server).run(ownerA);

    expect(server.entries.length, 3, reason: 'no duplicates from the old copy');
    expect(
      server.customers[customer]!['name'],
      'Muhammad Bello',
      reason: 'old customer copy does not win',
    );
    final local = LedgerRepository(phone2);
    final c = (await local.watchCustomer(customer).first)!;
    expect(
      c.balanceKobo,
      470000,
      reason: 'the phone catches up with entries made after the export',
    );
    expect(c.name, 'Muhammad Bello');
  });

  test('batching keeps same-time entries together', () {
    EntryRow row(String id, int created) => EntryRow(
      id: id,
      customerId: 'c',
      type: 'credit',
      amountKobo: 1,
      effectKobo: 1,
      recordedAt: 1,
      createdAt: created,
      note: null,
      reversesEntryId: null,
      correctsEntryId: null,
    );
    final batches = batchEntries([
      row('a', 1),
      row('b', 2),
      row('c', 2),
      row('d', 3),
    ], 2);
    expect(batches.map((b) => b.map((e) => e.id).toList()).toList(), [
      ['a', 'b', 'c'],
      ['d'],
    ]);
  });
}

/// Wraps the fake server and forces small pull pages.
class _SmallPages implements SyncServer {
  _SmallPages(this.inner, this.limit);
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
  Future<void> createStatementLink(
    String c,
    List<int> h, {
    required bool shareNotes,
  }) => inner.createStatementLink(c, h, shareNotes: shareNotes);
  @override
  Future<void> revokeStatementLinks(String c) => inner.revokeStatementLinks(c);
}
