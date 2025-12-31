import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// Milestone 0 proof that the bundled SQLite opens, writes and reads a file
/// in the app's private storage on this device. It is not the ledger store.
Future<String> runStorageCheck() async {
  final dir = await getApplicationSupportDirectory();
  final file = File('${dir.path}/m0_storage_check.db');
  final db = sqlite3.open(file.path);
  try {
    db.execute(
      'CREATE TABLE IF NOT EXISTS probe (id INTEGER PRIMARY KEY, at TEXT NOT NULL)',
    );
    db.execute('INSERT INTO probe (at) VALUES (?)', [
      DateTime.now().toUtc().toIso8601String(),
    ]);
    final version =
        db.select('SELECT sqlite_version() AS v').first['v'] as String;
    final rows = db.select('SELECT COUNT(*) AS n FROM probe').first['n'] as int;
    return 'SQLite $version · $rows write${rows == 1 ? '' : 's'} kept across launches';
  } finally {
    db.close();
  }
}
