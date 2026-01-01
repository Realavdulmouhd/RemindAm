import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app.dart';
import 'src/ledger/ledger_db.dart';
import 'src/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // App-private storage. Not visible to other apps or the user's files.
  final dir = await getApplicationSupportDirectory();
  final db = LedgerDb(
    NativeDatabase.createInBackground(File('${dir.path}/ledger.sqlite')),
  );
  runApp(
    ProviderScope(
      overrides: [ledgerDbProvider.overrideWithValue(db)],
      child: const RemindAmApp(),
    ),
  );
}
