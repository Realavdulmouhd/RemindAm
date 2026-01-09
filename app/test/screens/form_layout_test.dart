import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/screens/add_entry_sheet.dart';
import 'package:remindam/src/widgets/customer_row.dart';

import '../support/harness.dart';

// A small phone (320 x 568 dp) with a keyboard open and large text. Any
// overflow fails the test through Flutter's layout error reporting.
const small = Size(320, 568);
const keyboard = 260.0;

/// Save must sit fully above the keyboard and accept a tap.
Future<void> expectReachable(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  expect(button, findsOneWidget);
  final rect = tester.getRect(button);
  expect(
    rect.bottom,
    lessThanOrEqualTo(small.height - keyboard),
    reason: '$label is above the keyboard',
  );
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.height, greaterThanOrEqualTo(48));
  // The hit at its centre must land on the button, not on something above it.
  final target = tester.renderObject(button);
  final path = tester.hitTestOnBinding(rect.center).path.map((e) => e.target);
  expect(path.contains(target), isTrue, reason: '$label is not covered');
}

/// Opens a customer from Home by searching, so the row is at the top and
/// not hidden behind the Record button on a short screen.
Future<void> openCustomer(WidgetTester tester, String name) async {
  final search = find.widgetWithText(TextField, 'Search customers');
  await scrollTo(tester, search);
  await tester.enterText(search, name);
  await settle(tester);
  final row = find.descendant(
    of: find.byType(CustomerRow),
    matching: find.text(name),
  );
  await scrollTo(tester, row);
  await tester.tap(row);
  await settle(tester);
}

/// Scrolls the visible list until [finder] is built and on screen.
/// With large text on a short screen, Home's search row and buttons can
/// sit below the fold, where a lazily built list has not created them yet.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await settle(tester);
}

void main() {
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  for (final scale in [1.0, 1.5, 2.0]) {
    group('text scale $scale', () {
      // Navigation happens with the keyboard closed, as on a phone; each
      // test opens it once the form is showing.
      Future pump(WidgetTester tester) => pumpRemindAm(
        tester,
        size: small,
        textScale: scale,
        seed: seedSampleBook,
      );

      testWidgets('Add Entry: fields scroll, Save stays reachable', (
        tester,
      ) async {
        // Open the customer page without a keyboard, then simulate it
        // appearing once the sheet's field takes focus.
        final db = await pump(tester);
        await tester.tap(find.byTooltip('Record credit or payment'));
        await settle(tester);
        await tester.enterText(
          find.widgetWithText(TextField, 'Search customers').last,
          'Amina',
        );
        await settle(tester);
        await tester.tap(find.text('Amina Bello').last);
        await settle(tester);
        await setKeyboard(tester, keyboard);
        await expectReachable(tester, 'Save credit');
        await tester.enterText(
          find.widgetWithText(TextField, 'Note (optional)'),
          'rice',
        );
        await tester.ensureVisible(
          find.widgetWithText(TextField, 'Note (optional)'),
        );
        await settle(tester);
        await expectReachable(tester, 'Save credit');
        await tester.tap(find.widgetWithText(FilledButton, 'Save credit'));
        await settle(tester);
        expect(find.text('Enter an amount'), findsOneWidget);
        await finish(tester, db);
      });

      testWidgets('Correction: Save stays reachable', (tester) async {
        final db = await pump(tester);
        await openCustomer(tester, 'Amina Bello');
        final entry = find.text(wrappableAmount('+₦4,500'));
        await scrollTo(tester, entry);
        await tester.tap(entry);
        await settle(tester);
        await setKeyboard(tester, keyboard);
        await expectReachable(tester, 'Save correction');
        await finish(tester, db);
      });

      testWidgets('Customer form: Save stays reachable', (tester) async {
        final db = await pump(tester);
        await scrollTo(tester, find.byTooltip('Add customer'));
        await tester.tap(find.byTooltip('Add customer'));
        await settle(tester);
        await setKeyboard(tester, keyboard);
        await expectReachable(tester, 'Add customer');
        await finish(tester, db);
      });

      testWidgets('Shop form: Save stays reachable', (tester) async {
        final db = await pump(tester);
        await tester.tap(find.text('Settings'));
        await settle(tester);
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await settle(tester);
        await setKeyboard(tester, keyboard);
        await expectReachable(tester, 'Save');
        await finish(tester, db);
      });

      testWidgets(
        'Customer picker: list scrolls, New customer stays reachable',
        (tester) async {
          final db = await pump(tester);
          await tester.tap(find.byTooltip('Record credit or payment'));
          await settle(tester);
          await setKeyboard(tester, keyboard);
          final add = find.widgetWithText(OutlinedButton, 'New customer');
          expect(
            tester.getRect(add).bottom,
            lessThanOrEqualTo(small.height - keyboard),
          );
          await finish(tester, db);
        },
      );

      testWidgets('Onboarding: Start my book can be scrolled to and tapped', (
        tester,
      ) async {
        final db = await pumpRemindAm(tester, size: small, textScale: scale);
        final name = find.widgetWithText(TextField, 'Shop name');
        await scrollTo(tester, name);
        await tester.enterText(name, 'Musa Stores');
        await setKeyboard(tester, keyboard);
        final start = find.widgetWithText(FilledButton, 'Start my book');
        await scrollTo(tester, start);
        expect(
          tester.getRect(start).bottom,
          lessThanOrEqualTo(small.height - keyboard),
        );
        await tester.tap(start);
        await settle(tester);
        expect(find.text('Total owed to you'), findsOneWidget);
        await finish(tester, db);
      });
    });
  }

  testWidgets('Credit and Paid buttons fit at 2x text on a small phone', (
    tester,
  ) async {
    final db = await pumpRemindAm(
      tester,
      size: small,
      textScale: 2,
      seed: seedSampleBook,
    );
    await openCustomer(tester, 'Amina Bello');
    expect(find.byType(EntryTypeButton), findsNWidgets(2));
    await finish(tester, db);
  });
}
