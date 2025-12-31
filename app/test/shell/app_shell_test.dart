import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/shell/nav_bar.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  NavStyle? style,
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 800),
        disableAnimations: reduceMotion,
      ),
      child: RemindAmApp(forceStyle: style),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openCustomer(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home total counts only positive balances', (tester) async {
    await pumpApp(tester, style: NavStyle.material);
    // 4,500 + 12,750.50 + 890 + 32,000 = 50,140.50; the -500 credit is shown apart.
    expect(find.text('₦50,140.50'), findsOneWidget);
    expect(find.text('Customers hold ₦500 credit with you'), findsOneWidget);
  });

  testWidgets('home lists highest balance first', (tester) async {
    await pumpApp(tester, style: NavStyle.material);
    final yusuf = tester.getTopLeft(find.text('Yusuf Abdullahi')).dy;
    final chinedu = tester.getTopLeft(find.text('Chinedu Okafor')).dy;
    final amina = tester.getTopLeft(find.text('Amina Bello')).dy;
    expect(yusuf < chinedu && chinedu < amina, isTrue);
  });

  testWidgets('each tab keeps its own stack', (tester) async {
    await pumpApp(tester, style: NavStyle.material);
    await openCustomer(tester, 'Amina Bello');
    expect(find.text('History'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Storage check'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
      find.text('History'),
      findsOneWidget,
      reason: 'customer page survives tab switch',
    );
  });

  testWidgets('system back pops the tab stack before leaving it', (
    tester,
  ) async {
    await pumpApp(tester, style: NavStyle.material);
    await openCustomer(tester, 'Amina Bello');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('History'), findsNothing);
    expect(find.text('Total owed to you'), findsOneWidget);

    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.text('Total owed to you'),
      findsOneWidget,
      reason: 'back from a tab root goes Home',
    );
  });

  testWidgets('glass style blurs, solid style does not', (tester) async {
    await pumpApp(tester, style: NavStyle.floatingGlass);
    expect(find.byType(BackdropFilter), findsOneWidget);
    await pumpApp(tester, style: NavStyle.floatingSolid);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('floating bar exposes labelled, selectable buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, style: NavStyle.floatingGlass);
    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(find.bySemanticsLabel('Record credit or payment'), findsOneWidget);
    expect(
      tester.getSize(find.bySemanticsLabel('Customers')).height,
      greaterThanOrEqualTo(48),
    );
    handle.dispose();
  });

  testWidgets('reduce motion removes the selection slide', (tester) async {
    await pumpApp(tester, style: NavStyle.floatingGlass, reduceMotion: true);
    final pos = tester.widget<AnimatedPositioned>(
      find.byType(AnimatedPositioned),
    );
    expect(pos.duration, Duration.zero);
  });

  testWidgets('add entry rejects bad amounts and cannot save yet', (
    tester,
  ) async {
    await pumpApp(tester, style: NavStyle.material);
    await tester.tap(find.byTooltip('Record credit or payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1.234');
    await tester.pump();
    expect(find.text('Kobo can only have two digits'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '1,250.5');
    await tester.pump();
    expect(find.text('₦1,250.50'), findsOneWidget);
    final save = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(save.onPressed, isNull);
  });
}
