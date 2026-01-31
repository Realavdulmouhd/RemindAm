import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../money/kobo.dart';
import 'ledger_db.dart';
import 'models.dart';

const _uuid = Uuid();

/// Generates IDs for new records. UUID v4 from a secure random source.
String newId() => _uuid.v4();

/// The only way the app reads or writes the ledger.
///
/// Every write runs in one SQLite transaction together with its outbox
/// operation, so a record is never saved without the note that it still
/// needs to reach the cloud, and vice versa.
class LedgerRepository {
  LedgerRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LedgerDb _db;
  final DateTime Function() _clock;

  /// Test hook: runs inside the transaction just before it commits.
  /// Throwing from it must leave no trace of the write.
  Future<void> Function()? debugBeforeCommit;

  int _now() => _clock().toUtc().millisecondsSinceEpoch;

  Future<void> _enqueue(String kind, String entityId) => _db
      .into(_db.outbox)
      .insert(
        OutboxCompanion.insert(
          opId: newId(),
          kind: kind,
          entityId: entityId,
          createdAt: _now(),
        ),
      );

  Future<void> _beforeCommit() async {
    final hook = debugBeforeCommit;
    if (hook != null) await hook();
  }

  // ---------------------------------------------------------------- shop

  Stream<Shop?> watchShop() =>
      (_db.select(_db.shops)..limit(1)).watchSingleOrNull().map(
        (r) => r == null ? null : Shop(id: r.id, name: r.name, phone: r.phone),
      );

  Future<Shop?> currentShop() => watchShop().first;

  Future<Shop> createShop({required String name, String? phone}) async {
    final clean = _cleanName(name);
    return _db.transaction(() async {
      final existing = await currentShop();
      if (existing != null) {
        throw const LedgerException('This phone already has a shop book');
      }
      final id = newId();
      final now = _now();
      await _db
          .into(_db.shops)
          .insert(
            ShopsCompanion.insert(
              id: id,
              name: clean,
              phone: Value(_cleanPhone(phone)),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _enqueue('shop.upsert', id);
      await _beforeCommit();
      return Shop(id: id, name: clean, phone: _cleanPhone(phone));
    });
  }

  Future<void> updateShop({required String name, String? phone}) async {
    final clean = _cleanName(name);
    await _db.transaction(() async {
      final shop = await _requireShop();
      await _db.customUpdate(
        'UPDATE shops SET name = ?, phone = ?, updated_at = ?, version = version + 1 WHERE id = ?',
        variables: [
          Variable(clean),
          Variable(_cleanPhone(phone)),
          Variable(_now()),
          Variable(shop.id),
        ],
        updates: {_db.shops},
      );
      await _enqueue('shop.upsert', shop.id);
      await _beforeCommit();
    });
  }

  Future<Shop> _requireShop() async {
    final shop = await currentShop();
    if (shop == null) throw const LedgerException('Set up the shop first');
    return shop;
  }

  // ----------------------------------------------------------- customers

  Future<String> createCustomer({required String name, String? phone}) async {
    final clean = _cleanName(name);
    return _db.transaction(() async {
      final shop = await _requireShop();
      final id = newId();
      final now = _now();
      await _db
          .into(_db.customers)
          .insert(
            CustomersCompanion.insert(
              id: id,
              shopId: shop.id,
              name: clean,
              phone: Value(_cleanPhone(phone)),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _enqueue('customer.upsert', id);
      await _beforeCommit();
      return id;
    });
  }

  Future<void> updateCustomer(
    String id, {
    required String name,
    String? phone,
  }) async {
    final clean = _cleanName(name);
    await _db.transaction(() async {
      final changed = await _db.customUpdate(
        'UPDATE customers SET name = ?, phone = ?, updated_at = ?, version = version + 1 WHERE id = ?',
        variables: [
          Variable(clean),
          Variable(_cleanPhone(phone)),
          Variable(_now()),
          Variable(id),
        ],
        updates: {_db.customers},
      );
      if (changed != 1) throw const LedgerException('Customer not found');
      await _enqueue('customer.upsert', id);
      await _beforeCommit();
    });
  }

  static const _summarySql = '''
SELECT c.id, c.name, c.phone,
       COALESCE(SUM(e.effect_kobo), 0) AS balance,
       COUNT(e.id) AS entry_count,
       MAX(e.recorded_at) AS last_at
FROM customers c
LEFT JOIN entries e ON e.customer_id = c.id
WHERE c.archived_at IS NULL
GROUP BY c.id
''';

  /// All active customers with balances computed from their entries.
  /// Sorted highest balance first, then by name, then by ID so the order
  /// never depends on insertion order.
  Stream<List<CustomerSummary>> watchCustomers() => _db
      .customSelect(
        '$_summarySql ORDER BY balance DESC, c.name COLLATE NOCASE, c.id',
        readsFrom: {_db.customers, _db.entries},
      )
      .watch()
      .map((rows) => rows.map(_summary).toList());

  Stream<CustomerSummary?> watchCustomer(String id) => _db
      .customSelect(
        'SELECT * FROM ($_summarySql) WHERE id = ?',
        variables: [Variable(id)],
        readsFrom: {_db.customers, _db.entries},
      )
      .watchSingleOrNull()
      .map((r) => r == null ? null : _summary(r));

  CustomerSummary _summary(QueryRow r) {
    final last = r.readNullable<int>('last_at');
    return CustomerSummary(
      id: r.read<String>('id'),
      name: r.read<String>('name'),
      phone: r.readNullable<String>('phone'),
      balanceKobo: r.read<int>('balance'),
      entryCount: r.read<int>('entry_count'),
      lastRecordedAt: last == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(last, isUtc: true),
    );
  }

  /// Totals over positive and negative balances, kept apart.
  Stream<ShopTotals> watchTotals() => watchCustomers().map((list) {
    var owed = 0;
    var credit = 0;
    for (final c in list) {
      if (c.balanceKobo > 0) owed += c.balanceKobo;
      if (c.balanceKobo < 0) credit -= c.balanceKobo;
    }
    return ShopTotals(owedToShopKobo: owed, customerCreditKobo: credit);
  });

  // ------------------------------------------------------------- entries

  /// Newest first. Entries with equal times fall back to creation time,
  /// then ID, so the order is stable on every device.
  Stream<List<LedgerEntry>> watchEntries(String customerId) => _db
      .customSelect(
        '''
SELECT e.*, r.id AS reversed_by
FROM entries e
LEFT JOIN entries r ON r.reverses_entry_id = e.id
WHERE e.customer_id = ?
ORDER BY e.recorded_at DESC, e.created_at DESC, e.id DESC
''',
        variables: [Variable(customerId)],
        readsFrom: {_db.entries},
      )
      .watch()
      .map((rows) => rows.map(_entry).toList());

  LedgerEntry _entry(QueryRow r) => LedgerEntry(
    id: r.read<String>('id'),
    customerId: r.read<String>('customer_id'),
    type: EntryType.parse(r.read<String>('type')),
    amountKobo: r.read<int>('amount_kobo'),
    effectKobo: r.read<int>('effect_kobo'),
    note: r.readNullable<String>('note'),
    recordedAt: DateTime.fromMillisecondsSinceEpoch(
      r.read<int>('recorded_at'),
      isUtc: true,
    ),
    reversesEntryId: r.readNullable<String>('reverses_entry_id'),
    correctsEntryId: r.readNullable<String>('corrects_entry_id'),
    reversedBy: r.readNullable<String>('reversed_by'),
  );

  /// Records a credit or payment.
  ///
  /// [id] comes from the caller and is created once per entry form. If the
  /// same form is saved twice (a double tap, a retry after a crash), the
  /// second call finds the existing row and changes nothing. Returns true
  /// if this call wrote the entry.
  Future<bool> addEntry({
    required String id,
    required String customerId,
    required EntryType type,
    required int amountKobo,
    String? note,
    DateTime? recordedAt,
  }) async {
    if (type == EntryType.reversal) {
      throw const LedgerException('Use correctEntry to reverse an entry');
    }
    _checkAmount(amountKobo);
    return _db.transaction(() async {
      final existing = await (_db.select(
        _db.entries,
      )..where((e) => e.id.equals(id))).getSingleOrNull();
      if (existing != null) {
        if (existing.customerId != customerId ||
            existing.type != type.name ||
            existing.amountKobo != amountKobo) {
          throw const LedgerException('Entry ID reused for a different entry');
        }
        return false;
      }
      await _requireActiveCustomer(customerId);
      final now = _now();
      await _db
          .into(_db.entries)
          .insert(
            EntriesCompanion.insert(
              id: id,
              customerId: customerId,
              type: type.name,
              amountKobo: amountKobo,
              effectKobo: type == EntryType.credit ? amountKobo : -amountKobo,
              note: Value(_cleanNote(note)),
              recordedAt: (recordedAt ?? _clock())
                  .toUtc()
                  .millisecondsSinceEpoch,
              createdAt: now,
            ),
          );
      await _enqueue('entry.insert', id);
      await _beforeCommit();
      return true;
    });
  }

  /// Corrects an entry in one transaction:
  /// 1. a reversal that cancels the original's effect exactly, and
  /// 2. optionally, a replacement entry with the right amount.
  ///
  /// Both rows, or neither, are saved. The original stays in history.
  /// Returns the reversal's ID.
  Future<String> correctEntry({
    required String originalId,
    int? replacementKobo,
    EntryType? replacementType,
    String? reason,
  }) async {
    if (replacementKobo != null) _checkAmount(replacementKobo);
    return _db.transaction(() async {
      final original = await (_db.select(
        _db.entries,
      )..where((e) => e.id.equals(originalId))).getSingleOrNull();
      if (original == null) throw const LedgerException('Entry not found');
      if (original.type == 'reversal') {
        throw const LedgerException(
          'A correction cannot be reversed. Record a new entry instead.',
        );
      }
      final already = await (_db.select(
        _db.entries,
      )..where((e) => e.reversesEntryId.equals(originalId))).getSingleOrNull();
      if (already != null) {
        throw const LedgerException('This entry is already corrected');
      }

      final now = _now();
      final recordedAt = _clock().toUtc().millisecondsSinceEpoch;
      final reversalId = newId();
      await _db
          .into(_db.entries)
          .insert(
            EntriesCompanion.insert(
              id: reversalId,
              customerId: original.customerId,
              type: EntryType.reversal.name,
              amountKobo: original.amountKobo,
              effectKobo: -original.effectKobo,
              note: Value(_cleanNote(reason)),
              recordedAt: recordedAt,
              createdAt: now,
              reversesEntryId: Value(originalId),
            ),
          );
      await _enqueue('entry.insert', reversalId);

      if (replacementKobo != null) {
        final type = replacementType ?? EntryType.parse(original.type);
        if (type == EntryType.reversal) {
          throw const LedgerException('A replacement must be Credit or Paid');
        }
        final replacementId = newId();
        await _db
            .into(_db.entries)
            .insert(
              EntriesCompanion.insert(
                id: replacementId,
                customerId: original.customerId,
                type: type.name,
                amountKobo: replacementKobo,
                effectKobo: type == EntryType.credit
                    ? replacementKobo
                    : -replacementKobo,
                note: Value(original.note),
                // The replacement keeps the original's date: it states what
                // really happened then.
                recordedAt: original.recordedAt,
                createdAt: now,
                correctsEntryId: Value(originalId),
              ),
            );
        await _enqueue('entry.insert', replacementId);
      }
      await _beforeCommit();
      return reversalId;
    });
  }

  Future<void> _requireActiveCustomer(String id) async {
    final c = await (_db.select(
      _db.customers,
    )..where((x) => x.id.equals(id))).getSingleOrNull();
    if (c == null || c.archivedAt != null) {
      throw const LedgerException('Customer not found');
    }
  }

  // ----------------------------------------------------------- reminders

  /// Records that WhatsApp was opened with a reminder. This is all the app
  /// can know: not whether the message was sent or read.
  Future<void> logReminderOpened(String customerId, int balanceKobo) => _db
      .into(_db.reminderEvents)
      .insert(
        ReminderEventsCompanion.insert(
          id: newId(),
          customerId: customerId,
          openedAt: _now(),
          balanceKobo: balanceKobo,
        ),
      );

  /// When WhatsApp was last opened for this customer, or null.
  Stream<DateTime?> watchLastReminder(String customerId) => _db
      .customSelect(
        'SELECT MAX(opened_at) AS t FROM reminder_events WHERE customer_id = ?',
        variables: [Variable(customerId)],
        readsFrom: {_db.reminderEvents},
      )
      .watchSingle()
      .map((r) {
        final t = r.readNullable<int>('t');
        return t == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(t, isUtc: true);
      });

  // --------------------------------------------------------------- sync

  /// Operations saved on this phone that have not reached the cloud.
  /// Cloud sync does not exist yet, so this only grows.
  Stream<int> watchPendingCount() => _db
      .customSelect('SELECT COUNT(*) AS n FROM outbox', readsFrom: {_db.outbox})
      .watchSingle()
      .map((r) => r.read<int>('n'));

  // ------------------------------------------------------------- helpers

  static void _checkAmount(int kobo) {
    if (kobo < 1 || kobo > maxEntryKobo) {
      throw LedgerException(
        'Amount must be between 1 kobo and ${formatKobo(maxEntryKobo)}',
      );
    }
  }

  static String _cleanName(String name) {
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) throw const LedgerException('Name is required');
    if (clean.length > 80) throw const LedgerException('Name is too long');
    return clean;
  }

  static String? _cleanPhone(String? phone) {
    final clean = phone?.trim() ?? '';
    if (clean.isEmpty) return null;
    if (clean.length > 20 || !RegExp(r'^\+?[0-9 ()-]+$').hasMatch(clean)) {
      throw const LedgerException(
        'Phone can contain digits, spaces and a leading +',
      );
    }
    return clean;
  }

  static String? _cleanNote(String? note) {
    final clean = note?.trim() ?? '';
    if (clean.isEmpty) return null;
    if (clean.length > 200) throw const LedgerException('Note is too long');
    return clean;
  }
}
