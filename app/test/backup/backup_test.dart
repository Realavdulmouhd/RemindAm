import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/backup/book_file.dart';
import 'package:remindam/src/backup/book_io.dart';
import 'package:remindam/src/backup/book_store.dart';
import 'package:remindam/src/backup/csv_export.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';

/// Test data only.
Future<void> seed(LedgerRepository r) async {
  await r.createShop(name: 'Ọlá Provisions', phone: '+234 803 000 0000');
  final ola = await r.createCustomer(
    name: 'Ọláwálé Adébáyọ̀',
    phone: '0803 111 2222',
  );
  await r.addEntry(
    id: 'e-credit',
    customerId: ola,
    type: EntryType.credit,
    amountKobo: 1250050,
    note: 'Rice, "Mama Put" order 🍚',
  );
  await r.addEntry(
    id: 'e-paid',
    customerId: ola,
    type: EntryType.paid,
    amountKobo: 200000,
  );
  await r.correctEntry(originalId: 'e-paid', replacementKobo: 250000);
  final hack = await r.createCustomer(
    name: '=HYPERLINK("http://x.example","pay")',
  );
  await r.addEntry(
    id: 'e-overpay',
    customerId: hack,
    type: EntryType.paid,
    amountKobo: 50000,
    note: '+ trick, with comma',
  );
}

LedgerDb memoryDb() => LedgerDb(NativeDatabase.memory());

Future<BookFile> seededBook() async {
  final db = memoryDb();
  addTearDown(db.close);
  await seed(LedgerRepository(db));
  return (await readBook(db))!;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('book file round trip', () {
    test(
      'export, parse and restore into a fresh database reproduces the book',
      () async {
        final book = await seededBook();
        final parsed = BookFile.parse(utf8.encode(book.encode()));
        final fresh = memoryDb();
        addTearDown(fresh.close);
        await writeBook(fresh, parsed);
        final again = (await readBook(fresh))!;
        expect(again.contentSha256, book.contentSha256);
        expect(
          again.customers.map((c) => c.name),
          contains('Ọláwálé Adébáyọ̀'),
        );
        expect(again.entries.length, book.entries.length);
        expect(again.balances(), book.balances());
        // 12,500.50 owed minus the corrected 2,500 payment.
        expect(again.balances().values, contains(1000050));
        expect(again.owedToShopKobo, 1000050);
      },
    );

    test('restored correction links still obey the database rules', () async {
      final book = await seededBook();
      final fresh = memoryDb();
      addTearDown(fresh.close);
      await writeBook(fresh, book);
      final repo = LedgerRepository(fresh);
      expect(
        () => repo.correctEntry(originalId: 'e-paid'),
        throwsA(isA<LedgerException>()),
      );
      expect(
        () =>
            fresh.customStatement("DELETE FROM entries WHERE id = 'e-credit'"),
        throwsA(isA<SqliteException>()),
      );
    });

    test('every restored record is queued for sync', () async {
      final book = await seededBook();
      final fresh = memoryDb();
      addTearDown(fresh.close);
      await writeBook(fresh, book);
      final n =
          (await fresh
                  .customSelect('SELECT COUNT(*) AS n FROM outbox')
                  .getSingle())
              .read<int>('n');
      expect(n, 1 + book.customers.length + book.entries.length);
    });

    test('the checksum ignores export time but covers every record', () async {
      final a = await seededBook();
      final b = BookFile(
        exportedAt: a.exportedAt + 1000,
        schemaVersion: 1,
        shop: a.shop,
        customers: a.customers,
        entries: a.entries,
      );
      expect(b.contentSha256, a.contentSha256);
    });
  });

  group('bad files are refused before anything changes', () {
    late String good;
    setUp(() async => good = (await seededBook()).encode());

    void refuses(List<int> bytes, Matcher message) {
      expect(
        () => BookFile.parse(bytes),
        throwsA(
          isA<BookFileException>().having((e) => e.message, 'message', message),
        ),
      );
    }

    test('empty', () => refuses([], contains('empty')));
    test(
      'not JSON',
      () => refuses(utf8.encode('hello'), contains('not a RemindAm book')),
    );
    test(
      'truncated',
      () => refuses(
        utf8.encode(good.substring(0, good.length ~/ 2)),
        contains('damaged or incomplete'),
      ),
    );
    test('edited amount breaks a ledger rule', () {
      final edited = good.replaceFirst(
        '"amountKobo": 1250050',
        '"amountKobo": 1',
      );
      expect(edited, isNot(good));
      refuses(utf8.encode(edited), contains('not a valid credit'));
    });
    test('edit that keeps the rules is caught by the checksum', () {
      final edited = good.replaceFirst('Mama Put', 'Mama Pot');
      expect(edited, isNot(good));
      refuses(utf8.encode(edited), contains('checksum'));
    });
    test(
      'other JSON',
      () => refuses(
        utf8.encode('{"format":"other"}'),
        contains('not a RemindAm book'),
      ),
    );
    test('newer format version', () {
      final m = jsonDecode(good) as Map<String, Object?>..['version'] = 99;
      refuses(utf8.encode(jsonEncode(m)), contains('newer RemindAm'));
    });
    test(
      'oversized',
      () =>
          refuses(List.filled(maxBookFileBytes + 1, 32), contains('too large')),
    );
    test('missing field', () {
      final m = jsonDecode(good) as Map<String, Object?>;
      ((m['content'] as Map)['shop'] as Map).remove('name');
      refuses(utf8.encode(jsonEncode(m)), contains('shop name'));
    });
  });

  group('book rules', () {
    late BookFile base;
    setUp(() async => base = await seededBook());

    BookFile withEntries(List<EntryRecord> entries) => BookFile(
      exportedAt: base.exportedAt,
      schemaVersion: 1,
      shop: base.shop,
      customers: base.customers,
      entries: entries,
    );

    EntryRecord copy(
      EntryRecord e, {
      String? id,
      int? amount,
      int? effect,
      String? reverses,
    }) => EntryRecord(
      id: id ?? e.id,
      customerId: e.customerId,
      type: e.type,
      amountKobo: amount ?? e.amountKobo,
      effectKobo: effect ?? e.effectKobo,
      note: e.note,
      recordedAt: e.recordedAt,
      createdAt: e.createdAt,
      reversesEntryId: reverses ?? e.reversesEntryId,
      correctsEntryId: e.correctsEntryId,
    );

    test('duplicate entry IDs', () {
      expect(
        () => withEntries([...base.entries, base.entries.first]),
        throwsA(isA<BookFileException>()),
      );
    });
    test('effect that disagrees with the type', () {
      final bad = copy(
        base.entries.first,
        effect: -base.entries.first.effectKobo,
      );
      expect(
        () => withEntries([bad, ...base.entries.skip(1)]),
        throwsA(isA<BookFileException>()),
      );
    });
    test('correction that does not mirror its original', () {
      final rev = base.entries.firstWhere((e) => e.type == 'reversal');
      final bad = copy(
        rev,
        amount: rev.amountKobo + 1,
        effect: rev.effectKobo - 1,
      );
      expect(
        () => withEntries([...base.entries.where((e) => e.id != rev.id), bad]),
        throwsA(isA<BookFileException>()),
      );
    });
    test('an entry cancelled twice', () {
      final rev = base.entries.firstWhere((e) => e.type == 'reversal');
      expect(
        () => withEntries([...base.entries, copy(rev, id: 'second-rev')]),
        throwsA(isA<BookFileException>()),
      );
    });
    test('amount above the limit', () {
      final e = base.entries.first;
      expect(
        () => withEntries([
          copy(e, amount: 10000000001, effect: 10000000001),
          ...base.entries.skip(1),
        ]),
        throwsA(isA<BookFileException>()),
      );
    });
  });

  group('writing into the database', () {
    test('refuses a database that already has a book', () async {
      final book = await seededBook();
      final db = memoryDb();
      addTearDown(db.close);
      await seed(LedgerRepository(db));
      expect(() => writeBook(db, book), throwsStateError);
    });

    test('a failure part way leaves the database empty', () async {
      final book = await seededBook();
      final db = memoryDb();
      addTearDown(db.close);
      await db.customStatement(
        "CREATE TEMP TRIGGER fail_late BEFORE INSERT ON entries WHEN NEW.id = 'e-overpay' "
        "BEGIN SELECT RAISE(ABORT, 'simulated failure'); END",
      );
      await expectLater(writeBook(db, book), throwsA(isA<SqliteException>()));
      for (final t in ['shops', 'customers', 'entries', 'outbox']) {
        final n =
            (await db.customSelect('SELECT COUNT(*) AS n FROM $t').getSingle())
                .read<int>('n');
        expect(n, 0, reason: t);
      }
    });
  });

  group('CSV', () {
    test('spreadsheet-safe, Unicode-safe and in naira decimals', () async {
      final csv = bookToCsv(await seededBook());
      expect(csv.entries.startsWith('﻿'), isTrue);
      expect(csv.entries, contains('Ọláwálé Adébáyọ̀'));
      expect(csv.entries, contains('12500.50'));
      expect(csv.entries, contains('-2000.00'));
      // A formula typed as a name is stored as text, quoted because of the comma.
      expect(
        csv.customers,
        contains('"\'=HYPERLINK(""http://x.example"",""pay"")"'),
      );
      expect(csv.entries, contains("\"'+ trick, with comma\""));
      expect(csv.entries, contains('"Rice, ""Mama Put"" order 🍚"'));
      expect(csv.customers, contains('-500.00,has credit'));
    });

    test('naira decimals are exact for integer kobo', () {
      expect(nairaDecimal(1), '0.01');
      expect(nairaDecimal(-125050), '-1250.50');
      expect(nairaDecimal(10000000000), '100000000.00');
    });
  });

  group('replace and undo through the file store', () {
    late Directory dir;
    late BookStore store;
    late ProviderContainer container;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('remindam_restore');
      store = BookStore(dir, (f) => LedgerDb(NativeDatabase(f)));
      container = ProviderContainer(
        overrides: [
          initialLedgerDbProvider.overrideWithValue(store.open()),
          bookStoreProvider.overrideWithValue(store),
        ],
      );
    });
    tearDown(() async {
      await container.read(ledgerDbProvider).close();
      container.dispose();
      await dir.delete(recursive: true);
    });

    Future<BookFile> current() async =>
        (await readBook(container.read(ledgerDbProvider)))!;

    test(
      'restoring an older export replaces the book and keeps a copy for undo',
      () async {
        await seed(container.read(ledgerRepositoryProvider));
        final older = await current();
        // More work after the export.
        final repo = container.read(ledgerRepositoryProvider);
        final id = await repo.createCustomer(name: 'Later Customer');
        await repo.addEntry(
          id: 'later',
          customerId: id,
          type: EntryType.credit,
          amountKobo: 70000,
        );
        final newer = await current();

        await container.read(ledgerDbProvider.notifier).restore(older);
        expect((await current()).contentSha256, older.contentSha256);
        expect(
          await container.read(ledgerDbProvider.notifier).canUndoRestore(),
          isTrue,
        );

        await container.read(ledgerDbProvider.notifier).undoRestore();
        expect((await current()).contentSha256, newer.contentSha256);
      },
    );

    test('a staging failure leaves the current book untouched', () async {
      await seed(container.read(ledgerRepositoryProvider));
      final before = await current();
      final broken = BookFile(
        exportedAt: before.exportedAt,
        schemaVersion: 1,
        shop: before.shop,
        customers: const [],
        entries: const [],
      );
      // Make the staged write fail by placing a directory where the staging file goes.
      await Directory('${dir.path}/ledger.restore.sqlite').create();
      await expectLater(
        container.read(ledgerDbProvider.notifier).restore(broken),
        throwsA(anything),
      );
      expect((await current()).contentSha256, before.contentSha256);
    });
  });
}
