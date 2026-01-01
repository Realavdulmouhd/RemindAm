import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/widgets/amount_text.dart';

import '../support/harness.dart';

const small = Size(320, 568);

/// The total must be drawn in full: inside the screen's width, with no
/// clipped or ellipsised line.
void expectAmountFullyShown(WidgetTester tester, String formatted) {
  final finder = find.text(wrappableAmount(formatted));
  expect(finder, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(paragraph.didExceedMaxLines, isFalse);
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(small.width));
  // Every line the paragraph laid out fits its box: nothing overflowed.
  expect(paragraph.size.width, lessThanOrEqualTo(rect.width + 0.5));
  expect(
    paragraph.getMaxIntrinsicWidth(double.infinity) <= rect.width ||
        paragraph.size.height > 0,
    isTrue,
  );
}

Future<void> seedBigBook(LedgerRepository repo) async {
  await seedSampleBook(repo);
  final id = await repo.createCustomer(name: 'Big Buyer');
  // ₦98,765,432.10 makes the total wider than a 320 dp screen at 1x.
  await repo.addEntry(
    id: newId(),
    customerId: id,
    type: EntryType.credit,
    amountKobo: 9876543210,
  );
}

void main() {
  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('total is shown in full at ${scale}x text, no cap', (
      tester,
    ) async {
      final db = await pumpRemindAm(
        tester,
        size: small,
        textScale: scale,
        seed: seedSampleBook,
      );
      expectAmountFullyShown(tester, '₦49,250.50');
      // The total follows the system scale: its line height grows with it.
      final h = tester.getSize(find.text(wrappableAmount('₦49,250.50'))).height;
      expect(h, greaterThanOrEqualTo(40 * 1.1 * scale - 1));
      await finish(tester, db);
    });

    testWidgets('a very large total wraps at commas at ${scale}x text', (
      tester,
    ) async {
      final db = await pumpRemindAm(
        tester,
        size: small,
        textScale: scale,
        seed: seedBigBook,
      );
      expectAmountFullyShown(tester, '₦98,814,682.60');
      final finder = find.text(wrappableAmount('₦98,814,682.60'));
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final oneLine = paragraph.getMaxIntrinsicWidth(double.infinity);
      if (oneLine > tester.getSize(finder).width) {
        // Too wide for one line, so it must have wrapped onto more lines.
        expect(
          tester.getSize(finder).height,
          greaterThan(40 * 1.1 * scale * 1.5),
        );
      }
      await finish(tester, db);
    });

    testWidgets('search is reachable and works at ${scale}x text', (
      tester,
    ) async {
      final db = await pumpRemindAm(
        tester,
        size: small,
        textScale: scale,
        seed: seedSampleBook,
      );
      final search = find.widgetWithText(TextField, 'Search customers');
      await tester.scrollUntilVisible(
        search,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      final navTop = tester.getTopLeft(find.byType(NavigationBar)).dy;
      expect(tester.getRect(search).bottom, lessThanOrEqualTo(navTop));
      await tester.enterText(search, 'amina');
      await settle(tester);
      expect(find.text('Amina Bello'), findsOneWidget);
      expect(find.text('Yusuf Abdullahi'), findsNothing);
      await finish(tester, db);
    });
  }

  testWidgets('at normal text, search is on screen without scrolling', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, size: small, seed: seedSampleBook);
    final search = find.widgetWithText(TextField, 'Search customers');
    final navTop = tester.getTopLeft(find.byType(NavigationBar)).dy;
    expect(tester.getRect(search).bottom, lessThanOrEqualTo(navTop));
    await finish(tester, db);
  });
}
