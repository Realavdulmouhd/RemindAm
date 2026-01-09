import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';

import '../support/harness.dart';

const longName =
    'Alhaja Oluwaseyi Adebanjo-Okonkwo Wholesale Provisions and Sons';

Future<void> seedStates(LedgerRepository repo) async {
  await repo.createShop(name: 'Test Shop With A Rather Long Trading Name Ltd');
  final owes = await repo.createCustomer(name: longName);
  await repo.addEntry(
    id: newId(),
    customerId: owes,
    type: EntryType.credit,
    amountKobo: 9876543210,
  );
  final credit = await repo.createCustomer(name: 'Grace Eze');
  await repo.addEntry(
    id: newId(),
    customerId: credit,
    type: EntryType.paid,
    amountKobo: 50000,
  );
  final settled = await repo.createCustomer(name: 'Ibrahim Musa');
  await repo.addEntry(
    id: newId(),
    customerId: settled,
    type: EntryType.credit,
    amountKobo: 10000,
  );
  await repo.addEntry(
    id: newId(),
    customerId: settled,
    type: EntryType.paid,
    amountKobo: 10000,
  );
}

void main() {
  testWidgets('owed, credit and settled each have their own words', (
    tester,
  ) async {
    final db = await pumpRemindAm(
      tester,
      size: const Size(400, 1200),
      seed: seedStates,
    );
    expect(find.text('owes you'), findsOneWidget);
    expect(find.text('has credit'), findsOneWidget);
    expect(find.text('settled'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('screen readers hear the meaning, not only the amount', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final db = await pumpRemindAm(
      tester,
      size: const Size(400, 1200),
      seed: seedStates,
    );
    expect(
      find.bySemanticsLabel(RegExp('Has ₦500 credit with you')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'\bSettled\b')), findsOneWidget);
    await finish(tester, db);
    handle.dispose();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'long names and large amounts fit a 320 dp screen at ${scale}x',
      (tester) async {
        final db = await pumpRemindAm(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          seed: seedStates,
        );
        final row = find.text(longName);
        await tester.scrollUntilVisible(
          row,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
        expect(tester.getRect(row).right, lessThanOrEqualTo(320));
        await tester.tap(row);
        await settle(tester);
        // The customer page title shortens a long name to one line.
        expect(find.byType(AppBar), findsOneWidget);
        await finish(tester, db);
      },
    );
  }

  testWidgets(
    'Record is hidden on Settings and shown on ledger tabs (Android)',
    (tester) async {
      final db = await pumpRemindAm(tester, seed: seedStates);
      expect(find.byTooltip('Record credit or payment'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      await settle(tester);
      expect(find.byTooltip('Record credit or payment'), findsNothing);
      await tester.tap(find.text('Customers'));
      await settle(tester);
      expect(find.byTooltip('Record credit or payment'), findsOneWidget);
      await finish(tester, db);
    },
  );

  testWidgets('Diagnostics does not repeat the app version', (tester) async {
    // A tall screen so the whole Settings list, expanded, is built at once.
    final db = await pumpRemindAm(
      tester,
      size: const Size(400, 1600),
      seed: seedStates,
    );
    await tester.tap(find.text('Settings'));
    await settle(tester);
    await tester.tap(find.text('Details for support'));
    await settle(tester);
    expect(find.text('Changes recorded for future sync'), findsOneWidget);
    expect(find.textContaining('App version'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('dark appearance renders the ledger without layout errors', (
    tester,
  ) async {
    final db = await pumpRemindAm(
      tester,
      brightness: Brightness.dark,
      seed: seedStates,
    );
    expect(
      Theme.of(tester.element(find.text('Total owed to you'))).brightness,
      Brightness.dark,
    );
    await finish(tester, db);
  });
}
