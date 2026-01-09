import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/backup/book_store.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';
import 'package:remindam/src/shell/nav_bar.dart';

/// TEST DATA ONLY. Invented names; never shipped in the app.
Future<Map<String, String>> seedSampleBook(LedgerRepository repo) async {
  await repo.createShop(name: 'Test Provisions');
  final ids = <String, String>{};
  Future<void> customer(String name, List<(EntryType, int)> entries) async {
    final id = await repo.createCustomer(name: name);
    ids[name] = id;
    for (final (type, kobo) in entries) {
      await repo.addEntry(
        id: newId(),
        customerId: id,
        type: type,
        amountKobo: kobo,
      );
    }
  }

  await customer('Amina Bello', [(EntryType.credit, 450000)]);
  await customer('Chinedu Okafor', [
    (EntryType.credit, 1475050),
    (EntryType.paid, 200000),
  ]);
  await customer('Ibrahim Musa', [
    (EntryType.credit, 10000),
    (EntryType.paid, 10000),
  ]);
  await customer('Grace Eze', [(EntryType.paid, 50000)]);
  await customer('Yusuf Abdullahi', [(EntryType.credit, 3200000)]);
  return ids;
}

final _mediaQuery = ValueNotifier(const MediaQueryData());

/// Simulates the on-screen keyboard opening or closing.
Future<void> setKeyboard(WidgetTester tester, double height) async {
  _mediaQuery.value = _mediaQuery.value.copyWith(
    viewInsets: EdgeInsets.only(bottom: height),
  );
  await settle(tester);
}

Future<LedgerDb> pumpRemindAm(
  WidgetTester tester, {
  LedgerDb? db,
  NavStyle style = NavStyle.material,
  bool reduceMotion = false,
  Size size = const Size(360, 800),
  double textScale = 1,
  double keyboardHeight = 0,
  Brightness brightness = Brightness.light,
  BookStore? store,
  Future<void> Function(LedgerRepository repo)? seed,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  _mediaQuery.value = MediaQueryData(
    size: size,
    devicePixelRatio: 3,
    disableAnimations: reduceMotion,
    textScaler: TextScaler.linear(textScale),
    viewInsets: EdgeInsets.only(bottom: keyboardHeight),
    platformBrightness: brightness,
  );
  final database = db ?? LedgerDb(NativeDatabase.memory());
  if (seed != null) {
    await tester.runAsync(() => seed(LedgerRepository(database)));
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        initialLedgerDbProvider.overrideWithValue(database),
        if (store != null) bookStoreProvider.overrideWithValue(store),
      ],
      child: ValueListenableBuilder<MediaQueryData>(
        valueListenable: _mediaQuery,
        builder: (_, data, child) => MediaQuery(data: data, child: child!),
        child: RemindAmApp(forceStyle: style),
      ),
    ),
  );
  await settle(tester);
  return database;
}

/// Lets database futures finish, then lets the UI settle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();
  }
}

/// Unmounts the app and closes the database so no stream timers outlive
/// the test.
Future<void> finish(WidgetTester tester, LedgerDb db) async {
  await tester.pumpWidget(const SizedBox());
  // Close inside the test's fake clock: Drift finishes queries that were
  // started there, so closing from real time would wait forever.
  final closing = db.close();
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
  }
  await closing;
}

/// Makes every later write fail inside SQLite, the way a full disk or I/O
/// error would: the outbox insert aborts, so the whole transaction rolls
/// back. Returns a function that removes the fault.
Future<Future<void> Function()> injectWriteFailure(
  WidgetTester tester,
  LedgerDb db,
) async {
  await tester.runAsync(
    () => db.customStatement(
      "CREATE TEMP TRIGGER fail_writes BEFORE INSERT ON outbox "
      "BEGIN SELECT RAISE(ABORT, 'simulated storage failure'); END",
    ),
  );
  return () async {
    await tester.runAsync(
      () => db.customStatement('DROP TRIGGER temp.fail_writes'),
    );
  };
}

Future<(int entries, int outbox, int customers)> rowCounts(
  WidgetTester tester,
  LedgerDb db,
) async {
  final r = await tester.runAsync(
    () => db
        .customSelect(
          'SELECT (SELECT COUNT(*) FROM entries) AS e, (SELECT COUNT(*) FROM outbox) AS o, '
          '(SELECT COUNT(*) FROM customers) AS c',
        )
        .getSingle(),
  );
  return (r!.read<int>('e'), r.read<int>('o'), r.read<int>('c'));
}
