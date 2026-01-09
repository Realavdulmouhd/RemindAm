import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/backup/backup_platform.dart';
import 'package:remindam/src/backup/book_file.dart';
import 'package:remindam/src/backup/book_io.dart';
import 'package:remindam/src/backup/book_store.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';
import 'package:remindam/src/shell/nav_bar.dart';

import '../support/harness.dart' show settle;

/// Stands in for the share sheet and file picker.
class FakeBackupPlatform implements BackupPlatform {
  Map<String, String>? shared;
  List<int>? nextPick;

  @override
  Future<bool> shareFiles(
    Map<String, String> files, {
    required String subject,
    Rect? origin,
  }) async {
    shared = files;
    return true;
  }

  @override
  Future<List<int>?> pickBookFile() async => nextPick;
}

/// Test data only.
Future<BookFile> otherBook() async {
  final db = LedgerDb(NativeDatabase.memory());
  final r = LedgerRepository(db);
  await r.createShop(name: 'Restored Stores');
  final c = await r.createCustomer(name: 'Kemi Restored');
  await r.addEntry(
    id: newId(),
    customerId: c,
    type: EntryType.credit,
    amountKobo: 777700,
  );
  final book = (await readBook(db))!;
  await db.close();
  return book;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory dir;
  late BookStore store;
  late FakeBackupPlatform platform;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('remindam_ui_restore');
    store = BookStore(dir, (f) => LedgerDb(NativeDatabase(f)));
    platform = FakeBackupPlatform();
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> pump(
    WidgetTester tester, {
    Future<void> Function(LedgerRepository)? seed,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = store.open();
    if (seed != null) await tester.runAsync(() => seed(LedgerRepository(db)));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialLedgerDbProvider.overrideWithValue(db),
          bookStoreProvider.overrideWithValue(store),
          backupPlatformProvider.overrideWithValue(platform),
        ],
        child: const RemindAmApp(forceStyle: NavStyle.material),
      ),
    );
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final db = container.read(ledgerDbProvider);
    await tester.pumpWidget(const SizedBox());
    // Close inside fake time, as in the shared harness.
    final closing = db.close();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    await closing;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> seedShop(LedgerRepository r) async {
    await r.createShop(name: 'Abdul SHOP');
    final c = await r.createCustomer(name: 'Muhammad');
    await r.addEntry(
      id: newId(),
      customerId: c,
      type: EntryType.credit,
      amountKobo: 500000,
    );
  }

  testWidgets(
    'export shares a book file that restores, and warns it is not encrypted',
    (tester) async {
      await pump(tester, seed: seedShop);
      await tap(tester, 'Settings');
      await tap(tester, 'Export book');
      expect(find.textContaining('not encrypted'), findsOneWidget);
      await tap(tester, 'Share book file');
      final name = platform.shared!.keys.single;
      expect(name, endsWith('.remindam.json'));
      final book = BookFile.parse(utf8.encode(platform.shared![name]!));
      expect(book.shop.name, 'Abdul SHOP');
      expect(book.owedToShopKobo, 500000);
      await close(tester);
    },
  );

  testWidgets('CSV export shares entries and customers', (tester) async {
    await pump(tester, seed: seedShop);
    await tap(tester, 'Settings');
    await tap(tester, 'Export book');
    await tap(tester, 'Share spreadsheet (CSV)');
    expect(
      platform.shared!.keys.where((k) => k.endsWith('.csv')),
      hasLength(2),
    );
    await close(tester);
  });

  testWidgets('a new phone can restore a book from onboarding', (tester) async {
    platform.nextPick = utf8.encode(
      (await tester.runAsync(otherBook))!.encode(),
    );
    await pump(tester);
    await tap(tester, 'I have a RemindAm book file');
    expect(find.text('Restore this book'), findsOneWidget);
    expect(
      find.byType(CheckboxListTile),
      findsNothing,
      reason: 'nothing to replace',
    );
    await tap(tester, 'Restore this book');
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }
    expect(find.text('Restored Stores'), findsOneWidget);
    expect(find.text('Kemi Restored'), findsOneWidget);
    await close(tester);
  });

  testWidgets('replacing a book needs confirmation and can be undone', (
    tester,
  ) async {
    platform.nextPick = utf8.encode(
      (await tester.runAsync(otherBook))!.encode(),
    );
    await pump(tester, seed: seedShop);
    await tap(tester, 'Settings');
    await tap(tester, 'Restore from a book file');
    expect(find.textContaining('different book'), findsOneWidget);
    expect(
      find.textContaining('1 entry on this phone is not in this file'),
      findsOneWidget,
    );
    final replace = find.widgetWithText(FilledButton, 'Replace my book');
    expect(
      tester.widget<FilledButton>(replace).onPressed,
      isNull,
      reason: 'needs confirmation',
    );
    await tap(tester, 'I understand this replaces the book on this phone.');
    expect(tester.widget<FilledButton>(replace).onPressed, isNotNull);
    await tap(tester, 'Replace my book');
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }
    expect(
      find.text('Book restored. You can undo this in Settings.'),
      findsOneWidget,
    );
    expect(find.text('Undo last restore'), findsOneWidget);
    await tap(tester, 'Home');
    expect(find.text('Restored Stores'), findsOneWidget);
    expect(find.text('Muhammad'), findsNothing);
    await tap(tester, 'Settings');

    await tap(tester, 'Undo last restore');
    await tap(tester, 'Undo restore');
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }
    await tap(tester, 'Home');
    expect(find.text('Abdul SHOP'), findsOneWidget);
    expect(find.text('Muhammad'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a damaged file is refused and the book does not change', (
    tester,
  ) async {
    platform.nextPick = utf8.encode('{"format":"remindam-book","version":1');
    await pump(tester, seed: seedShop);
    await tap(tester, 'Settings');
    await tap(tester, 'Restore from a book file');
    expect(find.textContaining('damaged or incomplete'), findsOneWidget);
    expect(find.text('Replace my book'), findsNothing);
    await tap(tester, 'Home');
    expect(find.text('Abdul SHOP'), findsOneWidget);
    expect(find.text('Muhammad'), findsOneWidget);
    await close(tester);
  });

  testWidgets('restoring the same book again does nothing', (tester) async {
    await pump(tester, seed: seedShop);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final current = (await tester.runAsync(
      () => readBook(container.read(ledgerDbProvider)),
    ))!;
    platform.nextPick = utf8.encode(current.encode());
    await tap(tester, 'Settings');
    await tap(tester, 'Restore from a book file');
    expect(
      find.text('This file matches your book. Nothing to restore.'),
      findsOneWidget,
    );
    await close(tester);
  });
}
