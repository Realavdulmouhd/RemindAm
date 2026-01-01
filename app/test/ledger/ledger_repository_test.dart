import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/money/kobo.dart';

void main() {
  late LedgerDb db;
  late LedgerRepository repo;
  var tick = 0;
  // A fixed clock that moves one second per call, so ordering tests are
  // deterministic.
  DateTime clock() =>
      DateTime.utc(2026, 11, 30, 9).add(Duration(seconds: tick++));

  setUp(() async {
    tick = 0;
    db = LedgerDb(NativeDatabase.memory());
    repo = LedgerRepository(db, clock: clock);
    await repo.createShop(name: 'Test Shop');
  });
  tearDown(() => db.close());

  Future<int> balance(String id) async =>
      (await repo.watchCustomer(id).first)!.balanceKobo;
  Future<int> pending() => repo.watchPendingCount().first;
  Future<int> entryCount() async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM entries').getSingle())
          .read<int>('n');

  Future<void> add(String customer, EntryType type, int kobo, {String? id}) =>
      repo.addEntry(
        id: id ?? newId(),
        customerId: customer,
        type: type,
        amountKobo: kobo,
      );

  group('balances', () {
    test('credit raises, paid lowers, partial and full payment', () async {
      final c = await repo.createCustomer(name: 'Ada');
      await add(c, EntryType.credit, 450000);
      expect(await balance(c), 450000);
      await add(c, EntryType.paid, 125050);
      expect(await balance(c), 324950);
      await add(c, EntryType.paid, 324950);
      expect(await balance(c), 0);
    });

    test('overpayment gives a negative balance and is not clamped', () async {
      final c = await repo.createCustomer(name: 'Ada');
      await add(c, EntryType.credit, 100000);
      await add(c, EntryType.paid, 150000);
      expect(await balance(c), -50000);
    });

    test('total owed counts only positive balances', () async {
      final a = await repo.createCustomer(name: 'A');
      final b = await repo.createCustomer(name: 'B');
      final z = await repo.createCustomer(name: 'Z');
      await add(a, EntryType.credit, 300000);
      await add(b, EntryType.credit, 1);
      await add(z, EntryType.paid, 70000);
      final t = await repo.watchTotals().first;
      expect(t.owedToShopKobo, 300001);
      expect(t.customerCreditKobo, 70000);
    });

    test('largest entries sum without overflow', () async {
      final c = await repo.createCustomer(name: 'Big');
      for (var i = 0; i < 50; i++) {
        await add(c, EntryType.credit, maxEntryKobo);
      }
      expect(await balance(c), 50 * maxEntryKobo);
    });

    test('customers sort by balance, then name', () async {
      final b = await repo.createCustomer(name: 'bola');
      final a = await repo.createCustomer(name: 'Ade');
      final c = await repo.createCustomer(name: 'Chidi');
      await add(c, EntryType.credit, 5000);
      expect(b != a, isTrue);
      final names = (await repo.watchCustomers().first)
          .map((x) => x.name)
          .toList();
      expect(names, ['Chidi', 'Ade', 'bola']);
    });
  });

  group('amount rules', () {
    test('repository rejects zero and too-large amounts', () async {
      final c = await repo.createCustomer(name: 'Ada');
      expect(
        () => add(c, EntryType.credit, 0),
        throwsA(isA<LedgerException>()),
      );
      expect(
        () => add(c, EntryType.credit, maxEntryKobo + 1),
        throwsA(isA<LedgerException>()),
      );
      expect(() => add(c, EntryType.paid, -5), throwsA(isA<LedgerException>()));
      expect(await entryCount(), 0);
    });

    test('database rejects a wrong effect even if code is bypassed', () async {
      final c = await repo.createCustomer(name: 'Ada');
      expect(
        () => db.customStatement(
          "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at) "
          "VALUES ('x', '$c', 'paid', 100, 100, 0, 0)",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.customStatement(
          "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at) "
          "VALUES ('y', '$c', 'credit', 0, 0, 0, 0)",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('entry for a missing customer fails', () async {
      expect(
        () => add('nobody', EntryType.credit, 100),
        throwsA(isA<LedgerException>()),
      );
    });
  });

  group('immutability', () {
    test('saved entries cannot be updated or deleted', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      expect(
        () => db.customStatement(
          "UPDATE entries SET amount_kobo = 1 WHERE id = '$id'",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.customStatement("DELETE FROM entries WHERE id = '$id'"),
        throwsA(isA<SqliteException>()),
      );
      expect(await balance(c), 1000);
    });
  });

  group('atomic saves and duplicates', () {
    test('each save writes one entry and one outbox operation', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final before = await pending();
      await add(c, EntryType.credit, 1000);
      expect(await pending(), before + 1);
    });

    test('saving the same form twice records one financial effect', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      final first = await repo.addEntry(
        id: id,
        customerId: c,
        type: EntryType.credit,
        amountKobo: 5000,
      );
      final second = await repo.addEntry(
        id: id,
        customerId: c,
        type: EntryType.credit,
        amountKobo: 5000,
      );
      expect(first, isTrue);
      expect(second, isFalse);
      expect(await balance(c), 5000);
      expect(await entryCount(), 1);
    });

    test('two identical sales with different IDs are both kept', () async {
      final c = await repo.createCustomer(name: 'Ada');
      await add(c, EntryType.credit, 5000);
      await add(c, EntryType.credit, 5000);
      expect(await balance(c), 10000);
    });

    test('reusing an ID for a different entry is refused', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 5000, id: id);
      expect(
        () => add(c, EntryType.paid, 5000, id: id),
        throwsA(isA<LedgerException>()),
      );
    });

    test(
      'a failure before commit leaves neither entry nor outbox row',
      () async {
        final c = await repo.createCustomer(name: 'Ada');
        final before = await pending();
        repo.debugBeforeCommit = () async =>
            throw StateError('simulated crash');
        await expectLater(add(c, EntryType.credit, 1000), throwsStateError);
        repo.debugBeforeCommit = null;
        expect(await entryCount(), 0);
        expect(await pending(), before);
      },
    );
  });

  group('real SQLite write failures', () {
    // A temporary trigger makes the outbox insert abort inside SQLite, as
    // a full disk or I/O error would, after the entry row was written.
    Future<void> breakWrites() => db.customStatement(
      "CREATE TEMP TRIGGER fail_writes BEFORE INSERT ON outbox "
      "BEGIN SELECT RAISE(ABORT, 'simulated storage failure'); END",
    );
    Future<void> fixWrites() =>
        db.customStatement('DROP TRIGGER temp.fail_writes');

    test(
      'failed entry save leaves no entry or outbox row, and retry works',
      () async {
        final c = await repo.createCustomer(name: 'Ada');
        final before = await pending();
        final id = newId();
        await breakWrites();
        await expectLater(
          add(c, EntryType.credit, 5000, id: id),
          throwsA(isA<SqliteException>()),
        );
        expect(await entryCount(), 0);
        expect(await pending(), before);
        await fixWrites();
        expect(
          await repo.addEntry(
            id: id,
            customerId: c,
            type: EntryType.credit,
            amountKobo: 5000,
          ),
          isTrue,
        );
        expect(await balance(c), 5000);
        expect(await pending(), before + 1);
      },
    );

    test('failed customer create leaves nothing behind', () async {
      final before = await pending();
      await breakWrites();
      await expectLater(
        repo.createCustomer(name: 'Ada'),
        throwsA(isA<SqliteException>()),
      );
      expect(await repo.watchCustomers().first, isEmpty);
      expect(await pending(), before);
    });

    test('failed correction leaves the original untouched', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      await breakWrites();
      await expectLater(
        repo.correctEntry(originalId: id, replacementKobo: 2000),
        throwsA(isA<SqliteException>()),
      );
      await fixWrites();
      expect(await entryCount(), 1);
      expect(await balance(c), 1000);
      await repo.correctEntry(originalId: id, replacementKobo: 2000);
      expect(await balance(c), 2000);
    });
  });

  group('corrections', () {
    test('reverse and replace keeps history and fixes the balance', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final wrong = newId();
      await add(c, EntryType.credit, 50000, id: wrong); // meant 5,000
      await repo.correctEntry(originalId: wrong, replacementKobo: 500000);
      expect(await balance(c), 500000);
      final history = await repo.watchEntries(c).first;
      expect(history, hasLength(3));
      final original = history.firstWhere((e) => e.id == wrong);
      expect(original.isReversed, isTrue);
      expect(original.canCorrect, isFalse);
      final replacement = history.firstWhere((e) => e.correctsEntryId == wrong);
      expect(replacement.recordedAt, original.recordedAt);
    });

    test('reversing a payment adds the payment back', () async {
      final c = await repo.createCustomer(name: 'Ada');
      await add(c, EntryType.credit, 10000);
      final pay = newId();
      await add(c, EntryType.paid, 4000, id: pay);
      await repo.correctEntry(originalId: pay);
      expect(await balance(c), 10000);
    });

    test('an entry can be reversed only once', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      await repo.correctEntry(originalId: id);
      expect(
        () => repo.correctEntry(originalId: id),
        throwsA(isA<LedgerException>()),
      );
      expect(await balance(c), 0);
    });

    test('a reversal cannot itself be reversed', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      final rev = await repo.correctEntry(originalId: id);
      expect(
        () => repo.correctEntry(originalId: rev),
        throwsA(isA<LedgerException>()),
      );
    });

    test('a replacement can be corrected again', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      await repo.correctEntry(originalId: id, replacementKobo: 2000);
      final replacement = (await repo.watchEntries(c).first).firstWhere(
        (e) => e.correctsEntryId == id,
      );
      await repo.correctEntry(
        originalId: replacement.id,
        replacementKobo: 3000,
      );
      expect(await balance(c), 3000);
    });

    test('a failed correction saves nothing', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final id = newId();
      await add(c, EntryType.credit, 1000, id: id);
      repo.debugBeforeCommit = () async => throw StateError('simulated crash');
      await expectLater(
        repo.correctEntry(originalId: id, replacementKobo: 2000),
        throwsStateError,
      );
      repo.debugBeforeCommit = null;
      expect(await entryCount(), 1);
      expect(await balance(c), 1000);
    });

    test(
      'database refuses a reversal that does not mirror its original',
      () async {
        final c = await repo.createCustomer(name: 'Ada');
        final id = newId();
        await add(c, EntryType.credit, 1000, id: id);
        expect(
          () => db.customStatement(
            "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at, reverses_entry_id) "
            "VALUES ('r', '$c', 'reversal', 1000, -999, 0, 0, '$id')",
          ),
          throwsA(isA<SqliteException>()),
        );
      },
    );
  });

  group('ordering and customers', () {
    test('entries with equal recorded times have a stable order', () async {
      final c = await repo.createCustomer(name: 'Ada');
      final at = DateTime.utc(2026, 11, 30, 12);
      final ids = ['b', 'a', 'c'];
      for (final id in ids) {
        await repo.addEntry(
          id: id,
          customerId: c,
          type: EntryType.credit,
          amountKobo: 100,
          recordedAt: at,
        );
      }
      final order1 = (await repo.watchEntries(c).first)
          .map((e) => e.id)
          .toList();
      final order2 = (await repo.watchEntries(c).first)
          .map((e) => e.id)
          .toList();
      expect(order1, order2);
      expect(order1.toSet(), ids.toSet());
    });

    test('editing a customer bumps its version and queues an update', () async {
      final c = await repo.createCustomer(name: 'Ada', phone: '0803 000 0000');
      final before = await pending();
      await repo.updateCustomer(c, name: 'Ada Obi', phone: '');
      final row = await (db.select(
        db.customers,
      )..where((x) => x.id.equals(c))).getSingle();
      expect(row.name, 'Ada Obi');
      expect(row.phone, isNull);
      expect(row.version, 2);
      expect(await pending(), before + 1);
    });

    test('names are required and phones are optional but checked', () async {
      expect(
        () => repo.createCustomer(name: '   '),
        throwsA(isA<LedgerException>()),
      );
      expect(
        () => repo.createCustomer(name: 'Ada', phone: 'call me'),
        throwsA(isA<LedgerException>()),
      );
      final id = await repo.createCustomer(name: '  Ada   Obi ');
      expect((await repo.watchCustomer(id).first)!.name, 'Ada Obi');
    });

    test('a phone holds only one shop book', () async {
      expect(
        () => repo.createShop(name: 'Second'),
        throwsA(isA<LedgerException>()),
      );
    });
  });

  test('records survive closing and reopening the database file', () async {
    // setUp's in-memory database is still open; this test opens a second one
    // on purpose, on a different file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final dir = await Directory.systemTemp.createTemp('remindam_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/ledger.sqlite');

    var fileDb = LedgerDb(NativeDatabase(file));
    var r = LedgerRepository(fileDb);
    await r.createShop(name: 'Shop');
    final c = await r.createCustomer(name: 'Ada');
    await r.addEntry(
      id: newId(),
      customerId: c,
      type: EntryType.credit,
      amountKobo: 450000,
      note: 'rice',
    );
    await r.addEntry(
      id: newId(),
      customerId: c,
      type: EntryType.paid,
      amountKobo: 200000,
    );
    await fileDb.close();

    fileDb = LedgerDb(NativeDatabase(file));
    r = LedgerRepository(fileDb);
    final summary = await r.watchCustomer(c).first;
    expect(summary!.balanceKobo, 250000);
    final history = await r.watchEntries(c).first;
    expect(history.map((e) => e.amountKobo), containsAll([450000, 200000]));
    expect(history.any((e) => e.note == 'rice'), isTrue);
    expect(await r.watchPendingCount().first, 4);
    await fileDb.close();
  });
}
