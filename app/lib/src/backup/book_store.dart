import 'dart:io';

import '../ledger/ledger_db.dart';
import 'book_file.dart';
import 'book_io.dart';

/// Owns the book's database file and swaps it during a restore.
///
/// A restore never edits the current database. It builds the restored book
/// in a separate file, checks it, and only then swaps files. The previous
/// file is kept under `backups/` so the restore can be undone.
class BookStore {
  BookStore(this.dir, this.openFile);

  /// App-private folder that holds `ledger.sqlite`.
  final Directory dir;

  /// Opens a database on a file. Production uses a background isolate;
  /// tests use a plain native database.
  final LedgerDb Function(File file) openFile;

  File get mainFile => File('${dir.path}/ledger.sqlite');
  File get _staging => File('${dir.path}/ledger.restore.sqlite');
  Directory get backups => Directory('${dir.path}/backups');

  LedgerDb open() => openFile(mainFile);

  /// Step 1: writes [book] into a staging file and verifies it. The current
  /// book is untouched; a failure here leaves no trace.
  Future<void> stage(BookFile book) => stageWith((db) => writeBook(db, book));

  /// Step 1 for any source: [build] fills an empty staging database and
  /// throws if the result is not complete. The current book is untouched;
  /// a failure here leaves no trace.
  Future<T> stageWith<T>(Future<T> Function(LedgerDb db) build) async {
    await _deleteIfExists(_staging);
    final db = openFile(_staging);
    var staged = false;
    try {
      final result = await build(db);
      staged = true;
      return result;
    } finally {
      await db.close();
      if (!staged) await _deleteIfExists(_staging);
    }
  }

  /// Step 2: the caller has closed the current database. Moves it to
  /// `backups/<label>-<time>.sqlite` and puts the staged book in its place.
  /// Returns the backup file. Only `pre-restore` copies are offered for
  /// undo; a cloud recovery replaces an empty book and keeps its file as
  /// `pre-recovery` without offering it.
  Future<File> swapInStaged(
    DateTime now, {
    String label = 'pre-restore',
  }) async {
    if (!await _staging.exists()) throw StateError('Nothing staged');
    await backups.create(recursive: true);
    final backup = File(
      '${backups.path}/$label-${now.toUtc().millisecondsSinceEpoch}.sqlite',
    );
    if (await mainFile.exists()) await mainFile.rename(backup.path);
    try {
      await _staging.rename(mainFile.path);
    } catch (_) {
      // Put the old book back before reporting the failure.
      if (await backup.exists()) await backup.rename(mainFile.path);
      rethrow;
    }
    return backup;
  }

  /// The newest pre-restore copy, if any.
  Future<File?> latestPreRestore() async {
    if (!await backups.exists()) return null;
    final files = await backups
        .list()
        .where(
          (f) =>
              f is File &&
              f.path.contains('pre-restore-') &&
              f.path.endsWith('.sqlite'),
        )
        .cast<File>()
        .toList();
    if (files.isEmpty) return null;
    files.sort((a, b) => a.path.compareTo(b.path));
    return files.last;
  }

  /// Undo: the caller has closed the current database. The book being
  /// replaced is itself kept as `undone-<time>.sqlite`.
  Future<void> swapBack(File preRestore, DateTime now) async {
    await backups.create(recursive: true);
    final undone = File(
      '${backups.path}/undone-${now.toUtc().millisecondsSinceEpoch}.sqlite',
    );
    if (await mainFile.exists()) await mainFile.rename(undone.path);
    await preRestore.rename(mainFile.path);
  }

  static Future<void> _deleteIfExists(File f) async {
    if (await f.exists()) await f.delete();
    final journal = File('${f.path}-journal');
    if (await journal.exists()) await journal.delete();
  }
}
