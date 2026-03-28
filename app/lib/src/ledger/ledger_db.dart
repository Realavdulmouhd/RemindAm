// Drift column checks refer to the column being defined, which this lint
// misreads as recursion. The generated SQL is correct.
// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import '../money/kobo.dart';

import 'ledger_db.steps.dart';

part 'ledger_db.g.dart';

/// Business tables: shops, customers, entries.
/// Local implementation table: outbox (operations waiting for cloud sync).
///
/// IDs are client-generated UUIDs so records keep the same identity when
/// sync arrives. Times are UTC milliseconds since the epoch.

@DataClassName('ShopRow')
class Shops extends Table {
  TextColumn get id => text()();

  /// Supabase user ID once the owner links an account (Milestone 3).
  TextColumn get ownerId => text().nullable()();
  TextColumn get name => text().check(name.length.isBetweenValues(1, 80))();
  TextColumn get phone => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CustomerRow')
class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get shopId => text().references(Shops, #id)();
  TextColumn get name => text().check(name.length.isBetweenValues(1, 80))();
  TextColumn get phone => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  /// Increments on every local edit. Sync uses it to detect conflicting
  /// edits to customer details (Milestone 4).
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get archivedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('EntryRow')
class Entries extends Table {
  TextColumn get id => text()();
  TextColumn get customerId => text().references(Customers, #id)();

  /// 'credit', 'paid' or 'reversal'.
  TextColumn get type =>
      text().check(type.isIn(const ['credit', 'paid', 'reversal']))();

  /// Always positive. Direction comes from [type].
  IntColumn get amountKobo =>
      integer().check(amountKobo.isBetweenValues(1, maxEntryKobo))();

  /// Signed effect on the customer's balance: +amount for credit,
  /// -amount for paid, minus the original's effect for a reversal.
  /// Stored so a balance is one SUM. Triggers keep it consistent.
  IntColumn get effectKobo => integer()();
  TextColumn get note => text().nullable()();

  /// When the owner says it happened (phone clock, UTC).
  IntColumn get recordedAt => integer()();

  /// When this phone wrote the row. Not used for sync ordering.
  IntColumn get createdAt => integer()();

  /// Set on a reversal: the entry it cancels. Unique, so an entry can be
  /// reversed at most once.
  TextColumn get reversesEntryId =>
      text().nullable().unique().references(Entries, #id)();

  /// Set on a replacement entry: the entry it corrects. Display only.
  TextColumn get correctsEntryId =>
      text().nullable().references(Entries, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('OutboxRow')
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// Idempotency key the server will use to apply each operation once.
  TextColumn get opId => text().unique()();

  /// 'shop.upsert', 'customer.upsert' or 'entry.insert'.
  TextColumn get kind => text()();
  TextColumn get entityId => text()();
  IntColumn get createdAt => integer()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
}

/// What RemindAm knows about a reminder: that WhatsApp was opened with a
/// message, for which balance. It cannot know whether the owner sent it or
/// the customer read it. Local only: not exported and not synced.
@DataClassName('ReminderEventRow')
class ReminderEvents extends Table {
  TextColumn get id => text()();
  TextColumn get customerId => text().references(Customers, #id)();
  IntColumn get openedAt => integer()();
  IntColumn get balanceKobo => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Local sync bookkeeping (schema 3): the server cursor, the account the
/// book is linked to, and the time of the last complete sync.
@DataClassName('SyncStateRow')
class SyncState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The current statement link token for a customer (schema 3). The token is
/// a bearer secret: the server stores only its SHA-256. Kept on the phone so
/// the owner can share the same link again.
@DataClassName('StatementTokenRow')
class StatementTokens extends Table {
  TextColumn get customerId => text().references(Customers, #id)();
  TextColumn get token => text()();
  BoolColumn get shareNotes => boolean()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {customerId};
}

/// SQL the generated schema cannot express: immutability and correction
/// rules, enforced by the database so no code path can bypass them.
const _ledgerTriggers = [
  '''
CREATE TRIGGER entries_no_update BEFORE UPDATE ON entries
BEGIN SELECT RAISE(ABORT, 'ledger entries are immutable'); END
''',
  '''
CREATE TRIGGER entries_no_delete BEFORE DELETE ON entries
BEGIN SELECT RAISE(ABORT, 'ledger entries are immutable'); END
''',
  '''
CREATE TRIGGER entries_check_effect BEFORE INSERT ON entries
WHEN NEW.type IN ('credit', 'paid') AND (
  NEW.reverses_entry_id IS NOT NULL OR
  NEW.effect_kobo != CASE NEW.type WHEN 'credit' THEN NEW.amount_kobo ELSE -NEW.amount_kobo END
)
BEGIN SELECT RAISE(ABORT, 'entry effect does not match its type'); END
''',
  '''
CREATE TRIGGER entries_check_reversal BEFORE INSERT ON entries
WHEN NEW.type = 'reversal' AND NOT EXISTS (
  SELECT 1 FROM entries o
  WHERE o.id = NEW.reverses_entry_id
    AND o.type != 'reversal'
    AND o.customer_id = NEW.customer_id
    AND o.amount_kobo = NEW.amount_kobo
    AND o.effect_kobo = -NEW.effect_kobo
)
BEGIN SELECT RAISE(ABORT, 'invalid reversal'); END
''',
  'CREATE INDEX entries_customer_time ON entries (customer_id, recorded_at, id)',
  'CREATE INDEX customers_shop ON customers (shop_id)',
];

@DriftDatabase(
  tables: [
    Shops,
    Customers,
    Entries,
    Outbox,
    ReminderEvents,
    SyncState,
    StatementTokens,
  ],
)
class LedgerDb extends _$LedgerDb {
  LedgerDb(super.executor);

  /// Bump on every schema change and add a step in [migration].
  /// Never edit a released step: phones in the field may still need it.
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      for (final sql in _ledgerTriggers) {
        await customStatement(sql);
      }
    },
    onUpgrade: (m, from, to) async {
      // One step per version, in order. Released steps are never edited.
      if (from > to) {
        throw StateError(
          'This book was written by a newer RemindAm (schema $from).',
        );
      }
      await stepByStep(
        from1To2: (m, schema) async => m.createTable(schema.reminderEvents),
        from2To3: (m, schema) async {
          await m.createTable(schema.syncState);
          await m.createTable(schema.statementTokens);
        },
      )(m, from, to);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
