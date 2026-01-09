import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/screens/add_entry_sheet.dart';

import '../support/harness.dart';

const failureText =
    'Could not save on this phone. Nothing was recorded. '
    'Check that the phone has free storage, then try again.';

Future<void> enterField(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextField, label), text);
  await tester.pump();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}

FilledButton saveButton(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));

String fieldText(WidgetTester tester, String label) => tester
    .widget<TextField>(find.widgetWithText(TextField, label))
    .controller!
    .text;

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  testWidgets(
    'entry save failure keeps the form, saves nothing, and retry works',
    (tester) async {
      final db = await pumpRemindAm(tester, seed: seedSampleBook);
      final before = await rowCounts(tester, db);
      await tapText(tester, 'Amina Bello');
      await tester.tap(find.widgetWithText(EntryTypeButton, 'Paid'));
      await settle(tester);
      await enterField(tester, 'Amount', '1,250.50');
      await enterField(tester, 'Note (optional)', 'Part payment');

      final heal = await injectWriteFailure(tester, db);
      await tapText(tester, 'Save paid');
      expect(find.text(failureText), findsOneWidget);
      expect(find.textContaining('Saved on this phone'), findsNothing);
      expect(fieldText(tester, 'Amount'), '1,250.50');
      expect(fieldText(tester, 'Note (optional)'), 'Part payment');
      expect(
        saveButton(tester, 'Save paid').onPressed,
        isNotNull,
        reason: 'Save is usable again',
      );
      expect(
        await rowCounts(tester, db),
        before,
        reason: 'no partial entry or outbox row',
      );

      await heal();
      await tapText(tester, 'Save paid');
      expect(
        find.text('Saved on this phone: Paid ₦1,250.50 for Amina Bello'),
        findsOneWidget,
      );
      final after = await rowCounts(tester, db);
      expect(after.$1, before.$1 + 1);
      expect(after.$2, before.$2 + 1);
      await finish(tester, db);
    },
  );

  testWidgets('new customer failure keeps the name and allows retry', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    final before = await rowCounts(tester, db);
    await tester.tap(find.byTooltip('Add customer'));
    await settle(tester);
    await enterField(tester, 'Name', 'Bola Ade');
    final heal = await injectWriteFailure(tester, db);
    await tapText(tester, 'Add customer');
    expect(find.text(failureText), findsOneWidget);
    expect(fieldText(tester, 'Name'), 'Bola Ade');
    expect(await rowCounts(tester, db), before);
    await heal();
    await tapText(tester, 'Add customer');
    expect(
      find.text('History'),
      findsOneWidget,
      reason: 'opens the new customer',
    );
    expect((await rowCounts(tester, db)).$3, before.$3 + 1);
    await finish(tester, db);
  });

  testWidgets('correction failure keeps the original and allows retry', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    final before = await rowCounts(tester, db);
    await tapText(tester, 'Amina Bello');
    await tapText(tester, wrappableAmount('+₦4,500'));
    await enterField(tester, 'Correct amount', '4000');
    final heal = await injectWriteFailure(tester, db);
    await tapText(tester, 'Save correction');
    expect(find.text(failureText), findsOneWidget);
    expect(fieldText(tester, 'Correct amount'), '4000');
    expect(await rowCounts(tester, db), before);
    await heal();
    await tapText(tester, 'Save correction');
    expect(
      find.text('Corrected to ₦4,000. Saved on this phone.'),
      findsOneWidget,
    );
    await finish(tester, db);
  });

  testWidgets('shop edit failure keeps the values and allows retry', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await tester.tap(find.text('Settings'));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await settle(tester);
    await enterField(tester, 'Shop name', 'Musa Stores');
    final heal = await injectWriteFailure(tester, db);
    await tapText(tester, 'Save');
    expect(find.text(failureText), findsOneWidget);
    expect(fieldText(tester, 'Shop name'), 'Musa Stores');
    await heal();
    await tapText(tester, 'Save');
    expect(find.text(failureText), findsNothing);
    expect(find.textContaining('Musa Stores'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('onboarding failure keeps the shop name and allows retry', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester);
    await enterField(tester, 'Shop name', 'Musa Stores');
    final heal = await injectWriteFailure(tester, db);
    await tapText(tester, 'Start my book');
    expect(find.text(failureText), findsOneWidget);
    expect(fieldText(tester, 'Shop name'), 'Musa Stores');
    await heal();
    await tapText(tester, 'Start my book');
    expect(find.text('Total owed to you'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('a rule error shows its own message, not the storage one', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await tester.tap(find.byTooltip('Add customer'));
    await settle(tester);
    await enterField(tester, 'Name', 'Ada');
    await enterField(tester, 'Phone (optional)', 'call me');
    await tapText(tester, 'Add customer');
    expect(
      find.text('Phone can contain digits, spaces and a leading +'),
      findsOneWidget,
    );
    expect(find.text(failureText), findsNothing);
    await finish(tester, db);
  });
}
