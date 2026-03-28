// dart format width=80
// ignore_for_file: unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:remindam/src/ledger/ledger_db.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = LedgerDb(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // A book written by the published schema-1 app (shop, customer, credit,
  // payment and a correction, with the immutability triggers that app
  // created) must arrive in schema 2 unchanged and still protected.
  test('a schema 1 book upgrades to the current schema with every record intact', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    for (final sql in [
      "CREATE TRIGGER entries_no_update BEFORE UPDATE ON entries BEGIN SELECT RAISE(ABORT, 'ledger entries are immutable'); END",
      "CREATE TRIGGER entries_no_delete BEFORE DELETE ON entries BEGIN SELECT RAISE(ABORT, 'ledger entries are immutable'); END",
      "INSERT INTO shops (id, name, created_at, updated_at, version) VALUES ('s1', 'Abdul SHOP', 1764500000000, 1764500000000, 1)",
      "INSERT INTO customers (id, shop_id, name, phone, created_at, updated_at, version) VALUES ('c1', 's1', 'Muhammad', '0803 123 4567', 1764500000000, 1764500000000, 1)",
      "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at) VALUES ('e1', 'c1', 'credit', 500000, 500000, 1764500000000, 1764500000000)",
      "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at) VALUES ('e2', 'c1', 'paid', 100000, -100000, 1764500001000, 1764500001000)",
      "INSERT INTO entries (id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at, reverses_entry_id) VALUES ('e3', 'c1', 'reversal', 100000, 100000, 1764500002000, 1764500002000, 'e2')",
      "INSERT INTO outbox (op_id, kind, entity_id, created_at) VALUES ('o1', 'entry.insert', 'e3', 1764500002000)",
    ]) {
      await old.customStatement(sql);
    }
    await old.close();

    final db = LedgerDb(schema.newConnection());
    await verifier.migrateAndValidate(db, 3);
    final balance = await db
        .customSelect(
          "SELECT SUM(effect_kobo) AS b FROM entries WHERE customer_id = 'c1'",
        )
        .getSingle();
    expect(balance.read<int>('b'), 500000);
    expect(await db.select(db.entries).get(), hasLength(3));
    expect((await db.select(db.customers).getSingle()).phone, '0803 123 4567');
    expect(await db.select(db.outbox).get(), hasLength(1));
    expect(await db.select(db.reminderEvents).get(), isEmpty);
    expect(await db.select(db.syncState).get(), isEmpty);
    expect(await db.select(db.statementTokens).get(), isEmpty);
    await expectLater(
      db.customStatement("DELETE FROM entries WHERE id = 'e1'"),
      throwsA(anything),
      reason: 'the schema 1 triggers survive the upgrade',
    );
    await db.close();
  });

  test('a book from a newer app is refused instead of guessed at', () async {
    final schema = await verifier.schemaAt(3);
    final newer = v3.DatabaseAtV3(schema.newConnection());
    await newer.customStatement('PRAGMA user_version = 4');
    await newer.close();
    final db = LedgerDb(schema.newConnection());
    await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
    await db.close();
  });
}
