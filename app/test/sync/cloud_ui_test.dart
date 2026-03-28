import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remindam/src/app.dart';
import 'package:remindam/src/cloud/account.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:remindam/src/ledger/ledger_repository.dart';
import 'package:remindam/src/ledger/models.dart';
import 'package:remindam/src/providers.dart';
import 'package:remindam/src/screens/reminder_sheet.dart';
import 'package:remindam/src/shell/nav_bar.dart';
import 'package:remindam/src/statements/statement_links.dart';
import 'package:remindam/src/sync/sync_controller.dart';
import 'package:remindam/src/sync/sync_server.dart';

import '../support/fake_sync_server.dart';
import '../support/harness.dart';

class FakeAccountService implements AccountService {
  FakeAccountService(this.current);
  @override
  AccountState current;
  final _changes = StreamController<AccountState>.broadcast();
  int signIns = 0;
  int signOuts = 0;

  @override
  Stream<AccountState> get changes => _changes.stream;

  @override
  Future<void> signInWithGoogle() async {
    signIns++;
    current = const SignedIn(userId: 'owner-a', email: 'owner@example.test');
    _changes.add(current);
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    current = const SignedOut();
    _changes.add(current);
  }
}

void main() {
  group('statement tokens', () {
    test('256-bit, URL-safe, 43 characters', () {
      final t = newStatementToken(Random(1));
      expect(t.length, 43);
      expect(RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(t), isTrue);
      expect(newStatementToken(), isNot(newStatementToken()));
    });
    test('hash is SHA-256 of the token text, as the server computes it', () {
      const t = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789-_AbCdE';
      expect(statementTokenHash(t), sha256.convert(utf8.encode(t)).bytes);
      expect(statementTokenHash(t).length, 32);
    });
  });

  test(
    'retry delay doubles from 30 s to a 15-minute cap with bounded spread',
    () {
      final r = Random(7);
      expect(retryDelay(1, r).inSeconds, inInclusiveRange(30, 36));
      expect(retryDelay(2, r).inSeconds, inInclusiveRange(60, 72));
      expect(retryDelay(20, r).inSeconds, inInclusiveRange(900, 1080));
    },
  );

  late FakeAccountService account;
  late FakeSyncServer server;

  Future<LedgerDb> pump(
    WidgetTester tester, {
    required AccountState state,
    Future<void> Function(LedgerRepository)? seed,
  }) async {
    // Tall enough that the whole Settings list, including the account
    // rows, is built at once.
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    account = FakeAccountService(state);
    server = FakeSyncServer(accountId: state is SignedIn ? state.userId : null);
    final db = LedgerDb(NativeDatabase.memory());
    if (seed != null) await tester.runAsync(() => seed(LedgerRepository(db)));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialLedgerDbProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(account),
          syncServerProvider.overrideWithValue(server),
          externalUrlOpenerProvider.overrideWithValue((_) async => true),
        ],
        child: const RemindAmApp(forceStyle: NavStyle.material),
      ),
    );
    await settle(tester);
    return db;
  }

  Future<void> seed(LedgerRepository r) async {
    await r.createShop(name: 'Abdul SHOP');
    final c = await r.createCustomer(name: 'Muhammad', phone: '0803 123 4567');
    await r.addEntry(
      id: newId(),
      customerId: c,
      type: EntryType.credit,
      amountKobo: 500000,
    );
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  testWidgets(
    'signed out: the book works locally and Settings offers Google sign-in',
    (tester) async {
      final db = await pump(tester, state: const SignedOut(), seed: seed);
      expect(find.text('This phone only'), findsOneWidget);
      await tap(tester, 'Settings');
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(
        find.textContaining('keeps working without an account'),
        findsOneWidget,
      );
      await finish(tester, db);
    },
  );

  testWidgets('signing in links the book and syncs it; the chip says Synced', (
    tester,
  ) async {
    final db = await pump(tester, state: const SignedOut(), seed: seed);
    await tap(tester, 'Settings');
    server.accountId = 'owner-a';
    await tap(tester, 'Sign in with Google');
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    expect(account.signIns, 1);
    expect(server.entries.length, 1);
    expect(find.text('owner@example.test'), findsOneWidget);
    await tap(tester, 'Home');
    expect(find.textContaining('Synced'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets('a failed sync keeps everything on the phone and says so', (
    tester,
  ) async {
    final db = await pump(
      tester,
      state: const SignedIn(userId: 'owner-a', email: 'o@example.test'),
      seed: seed,
    );
    // First automatic sync succeeded; now the network drops.
    server.failNext = const SyncOffline();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await tester.runAsync(() async {
      await LedgerRepository(db).addEntry(
        id: newId(),
        customerId: (await db.select(db.customers).getSingle()).id,
        type: EntryType.paid,
        amountKobo: 1000,
      );
    });
    await tester.runAsync(
      () => container.read(syncControllerProvider.notifier).syncNow(),
    );
    await settle(tester);
    expect(container.read(syncControllerProvider).phase, SyncPhase.failed);
    expect(find.text('Sync failed'), findsOneWidget);
    final pendingRows = await tester.runAsync(() => db.select(db.outbox).get());
    expect(pendingRows, isNotEmpty);
    await finish(tester, db);
  });

  testWidgets('sign out keeps the book and explains waiting changes', (
    tester,
  ) async {
    final db = await pump(
      tester,
      state: const SignedIn(userId: 'owner-a', email: 'o@example.test'),
      seed: seed,
    );
    await tap(tester, 'Settings');
    await tap(tester, 'Sign out');
    expect(
      find.textContaining('Your book stays on this phone'),
      findsOneWidget,
    );
    await tap(tester, 'Sign out');
    expect(account.signOuts, 1);
    await tap(tester, 'Home');
    expect(find.text('Abdul SHOP'), findsOneWidget);
    expect(find.text('Muhammad'), findsOneWidget);
    await finish(tester, db);
  });

  testWidgets(
    'statement link: created after sync, shared in reminders, turned off',
    (tester) async {
      final db = await pump(
        tester,
        state: const SignedIn(userId: 'owner-a', email: 'o@example.test'),
        seed: seed,
      );
      for (var i = 0; i < 3; i++) {
        await settle(tester);
      }
      expect(server.entries.length, 1, reason: 'automatic sync on sign-in');
      await tap(tester, 'Muhammad');
      await tap(tester, 'Create statement link');
      expect(
        find.textContaining('Anyone who has the link can open it'),
        findsOneWidget,
      );
      await tap(tester, 'Create link');
      expect(find.text('Share statement'), findsOneWidget);
      final tokens = await tester.runAsync(
        () => db.select(db.statementTokens).get(),
      );
      expect(tokens!.single.token.length, 43);
      expect(tokens.single.shareNotes, isFalse);

      await tap(tester, 'Remind on WhatsApp');
      expect(
        find.textContaining(
          'https://remindam.pages.dev/s/#${tokens.single.token}',
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(180, 40));
      await settle(tester);

      await tap(tester, 'Turn off link');
      expect(find.text('Create statement link'), findsOneWidget);
      expect(
        await tester.runAsync(() => db.select(db.statementTokens).get()),
        isEmpty,
      );
      await finish(tester, db);
    },
  );

  testWidgets(
    'unsynced records keep the link out of reminders and block new links',
    (tester) async {
      final db = await pump(
        tester,
        state: const SignedIn(userId: 'owner-a', email: 'o@example.test'),
        seed: seed,
      );
      for (var i = 0; i < 3; i++) {
        await settle(tester);
      }
      await tap(tester, 'Muhammad');
      await tap(tester, 'Create statement link');
      await tap(tester, 'Create link');
      // A new entry that has not synced yet (the network is down).
      server.failNext = const SyncOffline();
      final customerId = (await tester.runAsync(
        () => db.select(db.customers).getSingle(),
      ))!.id;
      await tester.runAsync(
        () => LedgerRepository(db).addEntry(
          id: newId(),
          customerId: customerId,
          type: EntryType.credit,
          amountKobo: 1000,
        ),
      );
      await settle(tester);
      expect(find.textContaining('not synced yet'), findsWidgets);
      await tap(tester, 'Remind on WhatsApp');
      expect(find.textContaining('remindam.pages.dev/s/'), findsNothing);
      expect(find.textContaining('statement link is left out'), findsOneWidget);
      await finish(tester, db);
    },
  );
}
