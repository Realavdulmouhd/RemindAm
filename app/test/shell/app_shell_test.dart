import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/widgets/amount_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/screens/customer_screen.dart';
import 'package:remindam/src/screens/customers_screen.dart';
import 'package:remindam/src/screens/home_screen.dart';
import 'package:remindam/src/shell/nav_bar.dart';

import '../support/harness.dart';

Future<void> openCustomer(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await settle(tester);
}

void main() {
  testWidgets('home total counts only positive balances', (tester) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    // 4,500 + 12,750.50 + 32,000 = 49,250.50; Grace's ₦500 credit is shown apart.
    expect(find.text(wrappableAmount('₦49,250.50')), findsOneWidget);
    expect(find.text('Customers hold ₦500 credit with you'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('home lists highest balance first', (tester) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    double y(String s) => tester.getTopLeft(find.text(s)).dy;
    expect(y('Yusuf Abdullahi') < y('Chinedu Okafor'), isTrue);
    expect(y('Chinedu Okafor') < y('Amina Bello'), isTrue);
    await finish(tester, db);
  });

  testWidgets('each tab keeps its own stack', (tester) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await openCustomer(tester, 'Amina Bello');
    expect(find.text('History'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await settle(tester);
    expect(find.text('Your records'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await settle(tester);
    expect(
      find.text('History'),
      findsOneWidget,
      reason: 'customer page survives tab switch',
    );
    await finish(tester, db);
  });

  testWidgets('system back pops the tab stack before leaving it', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await openCustomer(tester, 'Amina Bello');
    await tester.binding.handlePopRoute();
    await settle(tester);
    // Home keeps its scroll position, so check which screens are on stage
    // rather than for a header that may be scrolled away.
    expect(find.byType(CustomerScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.text('Customers'));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(
      find.byType(HomeScreen),
      findsOneWidget,
      reason: 'back from a tab root goes Home',
    );
    expect(find.byType(CustomersScreen), findsNothing);
    await finish(tester, db);
  });

  testWidgets('glass style blurs, solid style does not', (tester) async {
    var db = await pumpRemindAm(
      tester,
      style: NavStyle.floatingGlass,
      seed: seedSampleBook,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    await finish(tester, db);
    db = await pumpRemindAm(
      tester,
      style: NavStyle.floatingSolid,
      seed: seedSampleBook,
    );
    expect(find.byType(BackdropFilter), findsNothing);
    await finish(tester, db);
  });

  testWidgets('floating bar exposes labelled, selectable buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final db = await pumpRemindAm(
      tester,
      style: NavStyle.floatingGlass,
      seed: seedSampleBook,
    );
    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(find.bySemanticsLabel('Record credit or payment'), findsOneWidget);
    expect(
      tester.getSize(find.bySemanticsLabel('Customers')).height,
      greaterThanOrEqualTo(48),
    );
    await finish(tester, db);
    handle.dispose();
  });

  testWidgets('reduce motion removes the selection slide', (tester) async {
    final db = await pumpRemindAm(
      tester,
      style: NavStyle.floatingGlass,
      reduceMotion: true,
      seed: seedSampleBook,
    );
    final pos = tester.widget<AnimatedPositioned>(
      find.byType(AnimatedPositioned),
    );
    expect(pos.duration, Duration.zero);
    await finish(tester, db);
  });
}
