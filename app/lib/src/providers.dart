import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backup/backup_platform.dart';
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
