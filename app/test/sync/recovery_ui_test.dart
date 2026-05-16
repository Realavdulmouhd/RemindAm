import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/backup/book_store.dart';
import 'package:remindam/src/cloud/account.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';
import 'package:remindam/src/shell/nav_bar.dart';
import 'package:remindam/src/sync/sync_engine.dart';

import '../support/fake_account_service.dart';
import '../support/fake_sync_server.dart';
import '../support/harness.dart';

void main() {
  late Directory dir;
  late BookStore store;
  late FakeSyncServer server;
  late FakeAccountService account;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('remindam_recovery_ui');
    store = BookStore(dir, (f) => LedgerDb(NativeDatabase(f)));
    server = FakeSyncServer(accountId: 'owner-a');
    account = FakeAccountService(const SignedOut());
  });
  tearDown(() => dir.delete(recursive: true));

  /// The book that was on the lost phone, already synced to the cloud.
  Future<void> seedCloud(WidgetTester tester) => tester.runAsync(() async {
    final lost = LedgerDb(NativeDatabase.memory());
    final repo = LedgerRepository(lost);
    await repo.createShop(name: 'Abdul SHOP');
    final musa = await repo.createCustomer(name: 'Musa');
    final amina = await repo.createCustomer(name: 'Amina');
    await repo.addEntry(
      id: 'e1',
      customerId: musa,
      type: EntryType.credit,
      amountKobo: 750000,
    );
    await repo.addEntry(
      id: 'e2',
      customerId: musa,
      type: EntryType.paid,
      amountKobo: 250000,
    );
    await repo.addEntry(
      id: 'e3',
      customerId: amina,
      type: EntryType.credit,
      amountKobo: 120000,
    );
    await SyncEngine(lost, server).run('owner-a');
    await lost.close();
  });

  Future<void> pump(WidgetTester tester, {bool cloud = true}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    server.accountId = null; // signed out until the owner signs in
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialLedgerDbProvider.overrideWithValue(store.open()),
          bookStoreProvider.overrideWithValue(store),
          if (cloud) ...[
            accountServiceProvider.overrideWithValue(account),
            syncServerProvider.overrideWithValue(server),
          ] else ...[
            accountServiceProvider.overrideWithValue(null),
            syncServerProvider.overrideWithValue(null),
          ],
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
    final closing = db.close();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    await closing;
  }

  Future<void> tapRestore(WidgetTester tester) async {
    final button = find.text('Sign in to restore my book');
    await tester.ensureVisible(button);
    await tester.tap(button);
    // Sign-in, the pull into a staging file and the file swap are real I/O.
    // The spinner animates meanwhile, so pump frames instead of settling.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(tester);
  }

  testWidgets('new phone: sign in to restore brings the whole book back', (
    tester,
  ) async {
    await seedCloud(tester);
    // Sign-in makes the fake server accept this owner, as Supabase would.
    account.userId = 'owner-a';
    await pump(tester);
    expect(find.text('Start your credit book'), findsOneWidget);
    account.onSignIn = () => server.accountId = 'owner-a';
    await tapRestore(tester);

    expect(account.signIns, 1);
    expect(find.text('Start your credit book'), findsNothing);
    expect(
      find.textContaining('Restored Abdul SHOP: 2 customers and 3 entries'),
      findsOneWidget,
    );
    expect(find.text('Musa'), findsOneWidget);
    expect(find.text('Amina'), findsOneWidget);
    expect(server.shops, hasLength(1), reason: 'no second shop in the cloud');
    await close(tester);
  });

  testWidgets('an account with no cloud book: says so, phone unchanged', (
    tester,
  ) async {
    account.userId = 'someone-new';
    await pump(tester);
    account.onSignIn = () => server.accountId = 'someone-new';
    await tapRestore(tester);
    expect(
      find.textContaining('No book was found in the cloud'),
      findsOneWidget,
    );
    expect(find.text('Start your credit book'), findsOneWidget);
    expect(await tester.runAsync(() => store.latestPreRestore()), isNull);
    await close(tester);
  });

  testWidgets('cancelled sign-in: phone unchanged, can try again', (
    tester,
  ) async {
    await seedCloud(tester);
    account.failSignIn = Exception('cancelled');
    await pump(tester);
    await tapRestore(tester);
    expect(
      find.textContaining(
        'Restore did not finish. Nothing on this phone changed.',
      ),
      findsOneWidget,
    );
    expect(find.text('Start your credit book'), findsOneWidget);

    account.failSignIn = null;
    account.onSignIn = () => server.accountId = 'owner-a';
    await tapRestore(tester);
    expect(find.text('Musa'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a build without cloud settings does not offer it', (
    tester,
  ) async {
    await pump(tester, cloud: false);
    expect(find.text('Start your credit book'), findsOneWidget);
    expect(find.text('Sign in to restore my book'), findsNothing);
    await close(tester);
  });
}
