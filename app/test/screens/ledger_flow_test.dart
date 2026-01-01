import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/screens/add_entry_sheet.dart';

import '../support/harness.dart';

Future<void> enterField(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextField, label), text);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Taps the Credit or Paid action button, not a history line with the
/// same word.
Future<void> tapAction(WidgetTester tester, String label) async {
  final button = find.widgetWithText(EntryTypeButton, label).first;
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settle(tester);
}

Future<int> entryCount(WidgetTester tester, LedgerDb db) async {
  final row = await tester.runAsync(
    () => db.customSelect('SELECT COUNT(*) AS n FROM entries').getSingle(),
  );
  return row!.read<int>('n');
}

void main() {
  testWidgets('first launch asks for the shop, then opens an empty book', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester);
    expect(find.text('Start your credit book'), findsOneWidget);
    await enterField(tester, 'Shop name', 'Musa Stores');
    await tapText(tester, 'Start my book');
    expect(find.text('Musa Stores'), findsOneWidget);
    expect(find.text('No customers yet.'), findsOneWidget);
    expect(find.text('₦0'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('create customer, add credit, record payment, reopen', (
    tester,
  ) async {
    final db = LedgerDb(NativeDatabase.memory());
    await pumpRemindAm(
      tester,
      db: db,
      seed: (repo) => repo.createShop(name: 'Musa Stores'),
    );

    await tapText(tester, 'Add your first customer');
    await enterField(tester, 'Name', 'Amina Bello');
    await enterField(tester, 'Phone (optional)', '0803 123 4567');
    await tapText(tester, 'Add customer');
    expect(find.text('History'), findsOneWidget);
    expect(find.text('No entries yet.'), findsOneWidget);

    await tapAction(tester, 'Credit');
    await enterField(tester, 'Amount', '4,500');
    await enterField(tester, 'Note (optional)', 'Rice and oil');
    await tapText(tester, 'Save credit');
    expect(
      find.text('Saved on this phone: Credit ₦4,500 for Amina Bello'),
      findsOneWidget,
    );
    // The large balance wraps at commas, so match its wrappable form.
    expect(find.text(wrappableAmount('₦4,500')), findsOneWidget);

    await tapAction(tester, 'Paid');
    await enterField(tester, 'Amount', '1500.50');
    await tapText(tester, 'Save paid');
    expect(find.text(wrappableAmount('₦2,999.50')), findsOneWidget);
    expect(find.text('owes'), findsOneWidget);

    // Reopen: a fresh widget tree reading the same database.
    await tester.pumpWidget(const SizedBox());
    await pumpRemindAm(tester, db: db);
    expect(
      find.text(wrappableAmount('₦2,999.50')),
      findsOneWidget,
      reason: 'Home total',
    );
    expect(find.text('₦2,999.50'), findsOneWidget, reason: 'customer row');
    await tapText(tester, 'Amina Bello');
    expect(find.textContaining('Rice and oil'), findsOneWidget);
    expect(find.text('+₦4,500'), findsOneWidget);
    expect(find.text('−₦1,500.50'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('Record from Home picks a customer first', (tester) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await tester.tap(find.byTooltip('Record credit or payment'));
    await settle(tester);
    expect(find.text('Who is it for?'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search customers').last,
      'grace',
    );
    await tester.pump();
    await tester.tap(find.text('Grace Eze').last);
    await settle(tester);
    await enterField(tester, 'Amount', '500');
    await tapText(tester, 'Save credit');
    expect(
      find.text('Saved on this phone: Credit ₦500 for Grace Eze'),
      findsOneWidget,
    );
    expect(
      find.textContaining('credit with you'),
      findsNothing,
      reason: 'Grace is now settled',
    );
    await finish(tester, db);
  });

  testWidgets('bad amounts show errors and save nothing', (tester) async {
    final ids = <String, String>{};
    final db = await pumpRemindAm(
      tester,
      seed: (r) async => ids.addAll(await seedSampleBook(r)),
    );
    final before = await entryCount(tester, db);
    await tapText(tester, 'Amina Bello');
    await tapAction(tester, 'Credit');
    await enterField(tester, 'Amount', '1.234');
    expect(find.text('Kobo can only have two digits'), findsOneWidget);
    await tapText(tester, 'Save credit');
    await enterField(tester, 'Amount', '');
    await tapText(tester, 'Save credit');
    expect(find.text('Enter an amount'), findsOneWidget);
    expect(await entryCount(tester, db), before);
    await finish(tester, db);
  });

  testWidgets('double tap on save records one entry', (tester) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    final before = await entryCount(tester, db);
    await tapText(tester, 'Amina Bello');
    await tapAction(tester, 'Paid');
    await enterField(tester, 'Amount', '1000');
    final save = find.text('Save paid');
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await settle(tester);
    expect(await entryCount(tester, db), before + 1);
    await finish(tester, db);
  });

  testWidgets('correcting an entry keeps it in history and fixes the balance', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await tapText(tester, 'Amina Bello');
    await tapText(tester, '+₦4,500');
    expect(find.text('Correct this entry'), findsOneWidget);
    await tapText(tester, 'Change the amount');
    await enterField(tester, 'Correct amount', '4000');
    await tapText(tester, 'Save correction');
    expect(find.text(wrappableAmount('₦4,000')), findsOneWidget);
    expect(find.text('Correction'), findsOneWidget);
    expect(find.text('Credit (corrected)'), findsOneWidget);
    expect(find.textContaining('Cancelled by a correction'), findsOneWidget);
    await finish(tester, db);
  });
}
