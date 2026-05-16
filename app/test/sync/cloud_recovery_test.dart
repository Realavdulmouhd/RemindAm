import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/backup/book_io.dart';
import 'package:remindam/src/backup/book_store.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/sync/cloud_recovery.dart';
import 'package:remindam/src/sync/sync_engine.dart';
import 'package:remindam/src/sync/sync_server.dart';

import '../support/fake_sync_server.dart';

const owner = 'owner-a';
DateTime fixedClock() => DateTime.utc(2026, 12, 5, 12);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late FakeSyncServer server;
  late LedgerDb lostPhone;
  late Directory dir;
  late BookStore newPhone;
  late Map<String, int> balancesBefore;

  Future<Map<String, int>> balances(LedgerDb db) async => {
    for (final c in await LedgerRepository(db).watchCustomers().first)
      c.id: c.balanceKobo,
  };

  // The lost phone: a book with several customers, payments, a correction,
  // a customer edited after their entries, and a customer with no entries.
  setUp(() async {
    server = FakeSyncServer(accountId: owner);
    lostPhone = LedgerDb(NativeDatabase.memory());
    final repo = LedgerRepository(lostPhone);
    await repo.createShop(name: 'Abdul SHOP', phone: '0803 000 1111');
    final musa = await repo.createCustomer(
      name: 'Musa',
      phone: '0803 123 4567',
    );
    final amina = await repo.createCustomer(name: 'Amina');
    await repo.createCustomer(name: 'No entries yet');
    var n = 0;
    Future<void> add(String c, EntryType t, int kobo) => repo.addEntry(
      id: 'e${n++}',
      customerId: c,
      type: t,
      amountKobo: kobo,
      note: 'note $n',
    );
    for (var i = 0; i < 30; i++) {
      await add(musa, EntryType.credit, 10000 + i);
      await add(amina, EntryType.credit, 2500);
    }
    await add(musa, EntryType.paid, 50000);
    await add(amina, EntryType.paid, 80000); // Amina now holds credit
    await repo.correctEntry(originalId: 'e0', replacementKobo: 9000);
    await SyncEngine(lostPhone, server).run(owner);
    // Edited in a later sync, so on the server the customer's change comes
    // after their entries. A new phone must still get the customer first.
    await repo.updateCustomer(musa, name: 'Musa Bello', phone: '0803 123 4567');
    await SyncEngine(lostPhone, server).run(owner);
    balancesBefore = await balances(lostPhone);

    dir = await Directory.systemTemp.createTemp('remindam_recovery');
    newPhone = BookStore(dir, (f) => LedgerDb(NativeDatabase(f)));
  });
  tearDown(() async {
    await lostPhone.close();
    await dir.delete(recursive: true);
  });

  Future<RecoveredBook> recover(SyncServer s) async {
    final recovered = await newPhone.stageWith(
      (db) => pullCloudBook(db, s, owner, clock: fixedClock),
    );
    await newPhone.swapInStaged(fixedClock(), label: 'pre-recovery');
    return recovered;
  }

  for (final pageSize in [500, 1]) {
    test('lost phone, new install, sign in: every customer, entry and balance '
        'returns (pull pages of $pageSize)', () async {
      final recovered = await recover(
        pageSize == 500 ? server : SmallPagesServer(server, pageSize),
      );
      expect(recovered.shopName, 'Abdul SHOP');
      expect(recovered.customers, 3);
      expect(recovered.entries, 64);

      final db = newPhone.open();
      addTearDown(db.close);
      final before = await readBook(lostPhone, clock: fixedClock);
      final after = await readBook(db, clock: fixedClock);
      expect(
        after!.contentSha256,
        before!.contentSha256,
        reason: 'shop, customers and entries are identical, field by field',
      );
      expect(await balances(db), balancesBefore);
      expect(await db.outbox.count().getSingle(), 0, reason: 'nothing to push');
      expect((await db.select(db.shops).getSingle()).ownerId, owner);
      expect(server.shops, hasLength(1), reason: 'no new shop was created');
      expect(
        await newPhone.latestPreRestore(),
        isNull,
        reason: 'the empty book is not offered as a restore to undo',
      );
    });
  }

  test('the restored book keeps syncing as the same book', () async {
    await recover(server);
    final db = newPhone.open();
    addTearDown(db.close);
    final repo = LedgerRepository(db);
    final musa = (await repo.watchCustomers().first).firstWhere(
      (c) => c.name == 'Musa Bello',
    );
    await repo.addEntry(
      id: 'after-recovery',
      customerId: musa.id,
      type: EntryType.credit,
      amountKobo: 1500,
    );
    await SyncEngine(db, server).run(owner);
    expect(server.balance(musa.id), balancesBefore[musa.id]! + 1500);
    expect(server.shops, hasLength(1));
  });

  test('an account with no cloud book changes nothing on the phone', () async {
    server.accountId = 'someone-else';
    await expectLater(recover(server), throwsA(isA<SyncNoCloudBook>()));
    expect(await newPhone.mainFile.exists(), isFalse);
    expect(
      dir.listSync().whereType<File>(),
      isEmpty,
      reason: 'no staging left',
    );
  });

  test(
    'a dropped connection leaves the phone empty, and a retry works',
    () async {
      server.failPullAfterPages = 3;
      await expectLater(
        recover(SmallPagesServer(server, 5)),
        throwsA(isA<SyncOffline>()),
      );
      expect(await newPhone.mainFile.exists(), isFalse);
      expect(dir.listSync().whereType<File>(), isEmpty);

      final recovered = await recover(server);
      expect(recovered.entries, 64);
    },
  );

  test('signed out: nothing is pulled', () async {
    server.accountId = null;
    await expectLater(recover(server), throwsA(isA<SyncSignedOut>()));
    expect(await newPhone.mainFile.exists(), isFalse);
  });

  test('refuses to pull into a database that already has a book', () async {
    final db = LedgerDb(NativeDatabase.memory());
    addTearDown(db.close);
    await LedgerRepository(db).createShop(name: 'Existing');
    await expectLater(pullCloudBook(db, server, owner), throwsStateError);
  });
}
