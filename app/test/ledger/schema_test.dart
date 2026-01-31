import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/ledger/ledger_db.dart';

void main() {
  late LedgerDb db;
  setUp(() => db = LedgerDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<Set<String>> names(String type) async {
    final rows = await db
        .customSelect(
          'SELECT name FROM sqlite_master WHERE type = ?',
          variables: [Variable(type)],
        )
        .get();
    return rows.map((r) => r.read<String>('name')).toSet();
  }

  test(
    'a new database has every table, trigger and index of schema 2',
    () async {
      expect(db.schemaVersion, 2);
      expect(
        await names('table'),
        containsAll([
          'shops',
          'customers',
          'entries',
          'outbox',
          'reminder_events',
        ]),
      );
      expect(
        await names('trigger'),
        containsAll([
          'entries_no_update',
          'entries_no_delete',
          'entries_check_effect',
          'entries_check_reversal',
        ]),
      );
      expect(
        await names('index'),
        containsAll(['entries_customer_time', 'customers_shop']),
      );
    },
  );

  test('foreign keys are enforced', () async {
    expect(
      () => db.customStatement(
        "INSERT INTO customers (id, shop_id, name, created_at, updated_at) VALUES ('c', 'no-shop', 'X', 0, 0)",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('user_version records the schema version', () async {
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    expect(row.data.values.single, 2);
  });
}
