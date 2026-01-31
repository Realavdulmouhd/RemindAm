import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';
import 'package:remindam/src/screens/reminder_sheet.dart';
import 'package:remindam/src/shell/nav_bar.dart';

import '../support/harness.dart';

void main() {
  final opened = <Uri>[];
  var openerWorks = true;

  setUp(() {
    opened.clear();
    openerWorks = true;
  });

  Future<LedgerDb> pump(
    WidgetTester tester,
    String? phone,
    int creditKobo,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = LedgerDb(NativeDatabase.memory());
    await tester.runAsync(() async {
      final r = LedgerRepository(db);
      await r.createShop(name: 'Musa Stores');
      final c = await r.createCustomer(name: 'Amina Bello', phone: phone);
      if (creditKobo != 0) {
        await r.addEntry(
          id: newId(),
          customerId: c,
          type: EntryType.credit,
          amountKobo: creditKobo,
        );
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialLedgerDbProvider.overrideWithValue(db),
          externalUrlOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return openerWorks;
          }),
        ],
        child: const RemindAmApp(forceStyle: NavStyle.material),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Amina Bello'));
    await settle(tester);
    await tester.tap(find.text('Remind on WhatsApp'));
    await settle(tester);
    return db;
  }

  testWidgets(
    'opens WhatsApp with the real balance and records only that it opened',
    (tester) async {
      final db = await pump(tester, '0803 123 4567', 450000);
      expect(find.text('To +2348031234567 on WhatsApp'), findsOneWidget);
      expect(
        find.textContaining('Your balance with us is ₦4,500'),
        findsOneWidget,
      );
      await tester.tap(find.text('Open WhatsApp'));
      await settle(tester);
      expect(opened.single.host, 'wa.me');
      expect(opened.single.path, '/2348031234567');
      expect(opened.single.queryParameters['text'], contains('₦4,500'));
      expect(
        find.text('WhatsApp opened. Send the message there if it looks right.'),
        findsOneWidget,
      );
      expect(find.textContaining('sent'), findsNothing);
      expect(find.textContaining('WhatsApp last opened'), findsOneWidget);
      await finish(tester, db);
    },
  );

  testWidgets('the owner can edit the message before opening WhatsApp', (
    tester,
  ) async {
    final db = await pump(tester, '08031234567', 450000);
    await tester.enterText(
      find.widgetWithText(TextField, 'Message'),
      'Hi Amina, small reminder: ₦4,500. Thanks!',
    );
    await tester.tap(find.text('Open WhatsApp'));
    await settle(tester);
    expect(
      opened.single.queryParameters['text'],
      'Hi Amina, small reminder: ₦4,500. Thanks!',
    );
    await finish(tester, db);
  });

  testWidgets('no phone number: asks for one and cannot open WhatsApp', (
    tester,
  ) async {
    final db = await pump(tester, null, 450000);
    expect(find.text('This customer has no phone number yet.'), findsOneWidget);
    expect(find.text('Open WhatsApp'), findsNothing);
    expect(find.text('Add a phone number'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('invalid number: explains and offers a fix', (tester) async {
    final db = await pump(tester, '01 234 5678', 450000);
    expect(
      find.textContaining('does not look like a WhatsApp number'),
      findsOneWidget,
    );
    expect(find.text('Fix the phone number'), findsOneWidget);
    expect(opened, isEmpty);
    await finish(tester, db);
  });

  testWidgets('WhatsApp missing: says so, records nothing, offers copy', (
    tester,
  ) async {
    openerWorks = false;
    final db = await pump(tester, '0803 123 4567', 450000);
    await tester.tap(find.text('Open WhatsApp'));
    await settle(tester);
    expect(find.textContaining('could not be opened'), findsOneWidget);
    expect(find.text('Copy message instead'), findsOneWidget);
    final events = await tester.runAsync(
      () => db.select(db.reminderEvents).get(),
    );
    expect(events, isEmpty);
    await finish(tester, db);
  });

  testWidgets('settled account: says no reminder is needed', (tester) async {
    final db = await pump(tester, '0803 123 4567', 0);
    expect(
      find.textContaining('You do not need to send a reminder'),
      findsOneWidget,
    );
    await finish(tester, db);
  });
}
