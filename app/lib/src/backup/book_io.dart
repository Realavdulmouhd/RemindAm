import 'package:drift/drift.dart';

import '../ledger/ledger_db.dart';
import '../ledger/ledger_repository.dart';
import 'book_file.dart';

/// Reads the whole book from [db]. Returns null when there is no shop yet.
Future<BookFile?> readBook(
  LedgerDb db, {
  DateTime Function() clock = DateTime.now,
}) async {
  final shop = await (db.select(db.shops)..limit(1)).getSingleOrNull();
  if (shop == null) return null;
  final customers =
      await (db.select(db.customers)..orderBy([
            (c) => OrderingTerm.asc(c.createdAt),
            (c) => OrderingTerm.asc(c.id),
          ]))
          .get();
  final entries =
      await (db.select(db.entries)..orderBy([
            (e) => OrderingTerm.asc(e.createdAt),
            (e) => OrderingTerm.asc(e.id),
          ]))
          .get();
  return BookFile(
    exportedAt: clock().toUtc().millisecondsSinceEpoch,
    schemaVersion: db.schemaVersion,
    shop: ShopRecord(
      id: shop.id,
      ownerId: shop.ownerId,
      name: shop.name,
      phone: shop.phone,
      createdAt: shop.createdAt,
      updatedAt: shop.updatedAt,
      version: shop.version,
    ),
    customers: [
      for (final c in customers)
        CustomerRecord(
          id: c.id,
          shopId: c.shopId,
          name: c.name,
          phone: c.phone,
          createdAt: c.createdAt,
          updatedAt: c.updatedAt,
          version: c.version,
          archivedAt: c.archivedAt,
        ),
    ],
    entries: [
      for (final e in entries)
        EntryRecord(
          id: e.id,
          customerId: e.customerId,
          type: e.type,
          amountKobo: e.amountKobo,
          effectKobo: e.effectKobo,
          note: e.note,
          recordedAt: e.recordedAt,
          createdAt: e.createdAt,
          reversesEntryId: e.reversesEntryId,
          correctsEntryId: e.correctsEntryId,
        ),
    ],
  );
}

/// Writes [book] into an **empty** database in one transaction, then checks
/// that counts and every customer's balance match the file.
///
/// Every restored record also gets an outbox row, so once sync exists the
/// server receives the restored book. Entry IDs are unchanged, so entries
/// the server already holds are not applied twice, and customer versions
/// let the server keep the newer copy of an edited customer.
Future<void> writeBook(LedgerDb db, BookFile book) async {
  await db.transaction(() async {
    final existing = await db
        .customSelect('SELECT COUNT(*) AS n FROM shops')
        .getSingle();
    if (existing.read<int>('n') != 0) {
      throw StateError('writeBook needs an empty database');
    }
    final s = book.shop;
    await db
        .into(db.shops)
        .insert(
          ShopsCompanion.insert(
            id: s.id,
            ownerId: Value(s.ownerId),
            name: s.name,
            phone: Value(s.phone),
            createdAt: s.createdAt,
            updatedAt: s.updatedAt,
            version: Value(s.version),
          ),
        );
    await _queue(db, 'shop.upsert', s.id);
    for (final c in book.customers) {
      await db
          .into(db.customers)
          .insert(
            CustomersCompanion.insert(
              id: c.id,
              shopId: c.shopId,
              name: c.name,
              phone: Value(c.phone),
              createdAt: c.createdAt,
              updatedAt: c.updatedAt,
              version: Value(c.version),
              archivedAt: Value(c.archivedAt),
            ),
          );
      await _queue(db, 'customer.upsert', c.id);
    }
    // Originals go in before the corrections that point at them; the
    // database triggers check each reversal against its original.
    final ordered = [
      ...book.entries.where(
        (e) => e.reversesEntryId == null && e.correctsEntryId == null,
      ),
      ...book.entries.where(
        (e) => e.reversesEntryId == null && e.correctsEntryId != null,
      ),
      ...book.entries.where((e) => e.reversesEntryId != null),
    ];
    final written = <String>{};
    var pending = ordered;
    while (pending.isNotEmpty) {
      final next = <EntryRecord>[];
      for (final e in pending) {
        final dependsOn = e.reversesEntryId ?? e.correctsEntryId;
        if (dependsOn != null && !written.contains(dependsOn)) {
          next.add(e);
          continue;
        }
        await db
            .into(db.entries)
            .insert(
              EntriesCompanion.insert(
                id: e.id,
                customerId: e.customerId,
                type: e.type,
                amountKobo: e.amountKobo,
                effectKobo: e.effectKobo,
                note: Value(e.note),
                recordedAt: e.recordedAt,
                createdAt: e.createdAt,
                reversesEntryId: Value(e.reversesEntryId),
                correctsEntryId: Value(e.correctsEntryId),
              ),
            );
        await _queue(db, 'entry.insert', e.id);
        written.add(e.id);
      }
      if (next.length == pending.length) {
        throw const BookFileException(
          'Some corrections point at each other in a loop.',
        );
      }
      pending = next;
    }
    await verifyBook(db, book);
  });
}

/// Compares the database with [book]: record counts and each customer's
/// balance. Throws [BookFileException] on any difference.
Future<void> verifyBook(LedgerDb db, BookFile book) async {
  Future<int> count(String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle())
          .read<int>('n');
  if (await count('customers') != book.customers.length ||
      await count('entries') != book.entries.length) {
    throw const BookFileException(
      'The restored book does not have the same number of records as the file.',
    );
  }
  final rows = await db
      .customSelect(
        'SELECT c.id, COALESCE(SUM(e.effect_kobo), 0) AS b FROM customers c '
        'LEFT JOIN entries e ON e.customer_id = c.id GROUP BY c.id',
      )
      .get();
  final expected = book.balances();
  for (final r in rows) {
    if (expected[r.read<String>('id')] != r.read<int>('b')) {
      throw const BookFileException(
        'A restored balance does not match the file.',
      );
    }
  }
}

Future<void> _queue(LedgerDb db, String kind, String entityId) => db
    .into(db.outbox)
    .insert(
      OutboxCompanion.insert(
        opId: newId(),
        kind: kind,
        entityId: entityId,
        createdAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
