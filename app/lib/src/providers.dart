import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'backup/backup_platform.dart';
import 'cloud/account.dart';
import 'cloud/cloud_config.dart';
import 'statements/statement_links.dart';
import 'sync/cloud_recovery.dart';
import 'sync/supabase_sync_server.dart';
import 'sync/sync_controller.dart';
import 'sync/sync_server.dart';
import 'backup/book_file.dart';
import 'backup/book_store.dart';
import 'ledger/ledger_db.dart';
import 'ledger/ledger_repository.dart';
import 'ledger/models.dart';

/// The database opened at start-up, supplied by main.dart or a test.
final initialLedgerDbProvider = Provider<LedgerDb>(
  (ref) =>
      throw UnimplementedError('initialLedgerDbProvider must be overridden'),
);

/// Owns the database file for restores. Null in tests that do not restore.
final bookStoreProvider = Provider<BookStore?>((ref) => null);

/// The open book. A restore replaces it; every provider below rebuilds.
final ledgerDbProvider = NotifierProvider<BookController, LedgerDb>(
  BookController.new,
);

class BookController extends Notifier<LedgerDb> {
  @override
  LedgerDb build() => ref.watch(initialLedgerDbProvider);

  BookStore get _store =>
      ref.read(bookStoreProvider) ??
      (throw StateError('Restore needs a BookStore'));

  /// Replaces the book with [book]. The new book is built and verified in a
  /// separate file first; the old file is kept for [undoRestore].
  Future<void> restore(
    BookFile book, {
    DateTime Function() clock = DateTime.now,
  }) async {
    final store = _store;
    await store.stage(book);
    await state.close();
    try {
      await store.swapInStaged(clock());
    } finally {
      state = store.open();
    }
  }

  /// Replaces an empty book with the signed-in owner's cloud book. The
  /// whole book is pulled into a staging file first; only a complete pull
  /// is swapped in.
  Future<RecoveredBook> restoreFromCloud({
    required SyncServer server,
    required String accountId,
    DateTime Function() clock = DateTime.now,
  }) async {
    final store = _store;
    if (await (state.select(state.shops)..limit(1)).getSingleOrNull() != null) {
      throw StateError('Cloud recovery is only offered for an empty book');
    }
    final recovered = await store.stageWith(
      (db) => pullCloudBook(db, server, accountId, clock: clock),
    );
    await state.close();
    try {
      await store.swapInStaged(clock(), label: 'pre-recovery');
    } finally {
      state = store.open();
    }
    return recovered;
  }

  Future<bool> canUndoRestore() async =>
      (await ref.read(bookStoreProvider)?.latestPreRestore()) != null;

  /// Puts back the book from before the most recent restore.
  Future<void> undoRestore({DateTime Function() clock = DateTime.now}) async {
    final store = _store;
    final previous = await store.latestPreRestore();
    if (previous == null) throw StateError('No restore to undo');
    await state.close();
    try {
      await store.swapBack(previous, clock());
    } finally {
      state = store.open();
    }
  }
}

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(ledgerDbProvider)),
);

final shopProvider = StreamProvider<Shop?>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchShop(),
);

final customersProvider = StreamProvider<List<CustomerSummary>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchCustomers(),
);

final totalsProvider = StreamProvider<ShopTotals>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchTotals(),
);

final pendingCountProvider = StreamProvider<int>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchPendingCount(),
);

final customerProvider = StreamProvider.family<CustomerSummary?, String>(
  (ref, id) => ref.watch(ledgerRepositoryProvider).watchCustomer(id),
);

final entriesProvider = StreamProvider.family<List<LedgerEntry>, String>(
  (ref, id) => ref.watch(ledgerRepositoryProvider).watchEntries(id),
);

/// File picker and share sheet. Tests replace it with a fake.
final backupPlatformProvider = Provider<BackupPlatform>(
  (ref) => const DeviceBackupPlatform(),
);

/// Whether a pre-restore copy exists. Re-checked whenever the book changes.
final canUndoRestoreProvider = FutureProvider<bool>((ref) {
  ref.watch(ledgerDbProvider);
  return ref.read(ledgerDbProvider.notifier).canUndoRestore();
});

final lastReminderProvider = StreamProvider.family<DateTime?, String>(
  (ref, id) => ref.watch(ledgerRepositoryProvider).watchLastReminder(id),
);

// ----------------------------------------------------------------- cloud

final cloudConfigProvider = Provider<CloudConfig>(
  (ref) => CloudConfig.fromEnvironment(),
);

/// Null when this build has no cloud settings. main.dart initialises
/// Supabase before the app starts when settings exist.
final accountServiceProvider = Provider<AccountService?>((ref) {
  final config = ref.watch(cloudConfigProvider);
  if (!config.isConfigured) return null;
  // iOS Google sign-in also needs its own client ID and a URL scheme in
  // Info.plist; without them the account stays unavailable on iOS.
  if (defaultTargetPlatform == TargetPlatform.iOS &&
      config.googleIosClientId.isEmpty) {
    return null;
  }
  return SupabaseAccountService(Supabase.instance.client, config);
});

final accountStateProvider = StreamProvider<AccountState>((ref) async* {
  final service = ref.watch(accountServiceProvider);
  if (service == null) {
    yield const AccountUnavailable();
    return;
  }
  yield service.current;
  yield* service.changes;
});

final syncServerProvider = Provider<SyncServer?>((ref) {
  if (ref.watch(accountServiceProvider) == null) return null;
  return SupabaseSyncServer(Supabase.instance.client);
});

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

final statementLinksProvider = Provider<StatementLinks?>((ref) {
  final server = ref.watch(syncServerProvider);
  if (server == null) return null;
  return StatementLinks(
    ref.watch(ledgerDbProvider),
    server,
    ref.watch(cloudConfigProvider).statementBaseUrl,
  );
});

final statementUrlProvider = StreamProvider.family<String?, String>(
  (ref, id) => watchStatementUrl(
    ref.watch(ledgerDbProvider),
    ref.watch(cloudConfigProvider).statementBaseUrl,
    id,
  ),
);

final hasUnsyncedProvider = StreamProvider.family<bool, String>(
  (ref, id) => watchHasUnsynced(ref.watch(ledgerDbProvider), id),
);
