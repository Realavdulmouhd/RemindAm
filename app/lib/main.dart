import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app.dart';
import 'src/backup/book_store.dart';
import 'src/ledger/ledger_db.dart';
import 'src/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // App-private storage. Not visible to other apps or the user's files.
  final dir = await getApplicationSupportDirectory();
  final store = BookStore(
    dir,
    (file) => LedgerDb(NativeDatabase.createInBackground(file)),
  );
  runApp(
    ProviderScope(
      overrides: [
        initialLedgerDbProvider.overrideWithValue(store.open()),
        bookStoreProvider.overrideWithValue(store),
      ],
      child: const RemindAmApp(),
    ),
  );
}
