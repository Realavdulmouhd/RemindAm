import '../format/lagos_time.dart';
import 'book_file.dart';

/// Spreadsheet copies of a book. CSV is for reading and sums, not for
/// restoring: it leaves out IDs that restore needs. Use the book file to
/// restore.
///
/// Both files start with a UTF-8 byte order mark so spreadsheet apps read
/// names such as "Ọlá" correctly.
class CsvFiles {
  const CsvFiles({required this.entries, required this.customers});
  final String entries;
  final String customers;
}

CsvFiles bookToCsv(BookFile book) {
  final names = {for (final c in book.customers) c.id: c};
  final entryRows = <List<String>>[
    [
      'date_lagos',
      'customer',
      'customer_phone',
      'type',
      'amount_naira',
      'balance_change_naira',
      'note',
      'entry_id',
      'customer_id',
      'cancels_entry_id',
      'corrects_entry_id',
      'recorded_at_utc',
    ],
    for (final e in book.entries)
      [
        formatLagosDateTime(
          DateTime.fromMillisecondsSinceEpoch(e.recordedAt, isUtc: true),
        ),
        names[e.customerId]!.name,
        names[e.customerId]!.phone ?? '',
        _typeLabel(e.type),
        nairaDecimal(e.amountKobo),
        nairaDecimal(e.effectKobo),
        e.note ?? '',
        e.id,
        e.customerId,
        e.reversesEntryId ?? '',
        e.correctsEntryId ?? '',
        DateTime.fromMillisecondsSinceEpoch(
          e.recordedAt,
          isUtc: true,
        ).toIso8601String(),
      ],
  ];
  final balances = book.balances();
  final customerRows = <List<String>>[
    ['customer', 'phone', 'balance_naira', 'status', 'customer_id'],
    for (final c in book.customers)
      [
        c.name,
        c.phone ?? '',
        nairaDecimal(balances[c.id]!),
        balances[c.id]! > 0
            ? 'owes the shop'
            : (balances[c.id]! < 0 ? 'has credit' : 'settled'),
        c.id,
      ],
  ];
  return CsvFiles(
    entries: _encode(entryRows),
    customers: _encode(customerRows),
  );
}

String _typeLabel(String type) => switch (type) {
  'credit' => 'Credit',
  'paid' => 'Paid',
  _ => 'Correction',
};

/// Kobo as a plain decimal string, for example 125050 -> "1250.50".
String nairaDecimal(int kobo) {
  final sign = kobo < 0 ? '-' : '';
  final abs = kobo.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

String _encode(List<List<String>> rows) =>
    '﻿${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';

/// RFC 4180 quoting, plus a guard against spreadsheet formulas: a text cell
/// that starts with = + - @ tab or carriage return gets a leading
/// apostrophe, so "=HYPERLINK(...)" typed as a customer name stays text.
/// Numeric columns are produced by [nairaDecimal] and never start with a
/// formula character other than a minus sign on a real number.
String _cell(String value) {
  var v = value;
  final isNumber = RegExp(r'^-?\d+\.\d{2}$').hasMatch(v);
  if (!isNumber && v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\r\n]'))) v = '"${v.replaceAll('"', '""')}"';
  return v;
}
