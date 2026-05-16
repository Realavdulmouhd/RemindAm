import 'package:drift/drift.dart';

import '../ledger/ledger_db.dart';
import 'sync_engine.dart';
import 'sync_server.dart';

/// What a cloud recovery brought back.
class RecoveredBook {
  const RecoveredBook({
    required this.shopName,
    required this.customers,
    required this.entries,
  });
  final String shopName;
  final int customers;
  final int entries;
}

/// Builds the signed-in owner's cloud book into [db], which must be empty.
///
/// Used on a new phone: it creates no new shop on the server and writes no
/// outbox rows, so nothing is pushed back. The pull runs to the end before
/// this returns; [BookStore.stageWith] then swaps the result in whole, so a
/// dropped connection leaves the phone as it was.
///
/// Throws [SyncNoCloudBook] when the account has no book, and the other
/// [SyncFailure]s for connection and session problems.
Future<RecoveredBook> pullCloudBook(
  LedgerDb db,
  SyncServer server,
  String accountId, {
  DateTime Function()? clock,
}) async {
  if (await (db.select(db.shops)..limit(1)).getSingleOrNull() != null) {
    throw StateError('Cloud recovery needs an empty database');
  }
  final shop = await server.myShop();
  if (shop == null) throw const SyncNoCloudBook();
  await db
      .into(db.shops)
      .insert(
        ShopsCompanion.insert(
          id: shop['id']! as String,
          name: shop['name']! as String,
          phone: Value(shop['phone'] as String?),
          createdAt: shop['created_at']! as int,
          updatedAt: shop['updated_at']! as int,
          version: Value(shop['version']! as int),
          ownerId: Value(accountId),
        ),
      );
  await SyncEngine(db, server, clock: clock).run(accountId);

  final customers = await db.customers.count().getSingle();
  final entries = await db.entries.count().getSingle();
  if (await db.outbox.count().getSingle() != 0) {
    throw StateError('Cloud recovery must not queue anything to push');
  }
  return RecoveredBook(
    shopName: shop['name']! as String,
    customers: customers,
    entries: entries,
  );
}
