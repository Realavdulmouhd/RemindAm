import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../money/kobo.dart';

/// The RemindAm book file: a complete, versioned copy of one shop's book.
///
/// It is plain JSON and is **not encrypted**. Anyone who opens the file can
/// read customer names, phone numbers, notes and balances.
///
/// Layout (version 1):
/// ```json
/// {
///   "format": "remindam-book",
///   "version": 1,
///   "exportedAt": 1764500000000,
///   "schemaVersion": 1,
///   "contentSha256": "<hex>",
///   "content": { "shop": {...}, "customers": [...], "entries": [...] }
/// }
/// ```
/// `contentSha256` covers the canonical encoding of `content` (keys sorted,
/// no spaces), so a truncated or hand-edited file is rejected.
const bookFormat = 'remindam-book';
const bookFormatVersion = 1;

/// Files larger than this are refused before parsing. A book with 100,000
/// entries is about 30 MB, far beyond a pilot shop's book.
const maxBookFileBytes = 40 * 1024 * 1024;

class ShopRecord {
  const ShopRecord({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.phone,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
  });

  final String id;
  final String? ownerId;
  final String name;
  final String? phone;
  final int createdAt;
  final int updatedAt;
  final int version;

  Map<String, Object?> toJson() => {
    'id': id,
    'ownerId': ownerId,
    'name': name,
    'phone': phone,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'version': version,
  };
}

class CustomerRecord {
  const CustomerRecord({
    required this.id,
    required this.shopId,
    required this.name,
    required this.phone,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    required this.archivedAt,
  });

  final String id;
  final String shopId;
  final String name;
  final String? phone;
  final int createdAt;
  final int updatedAt;
  final int version;
  final int? archivedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'shopId': shopId,
    'name': name,
    'phone': phone,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'version': version,
    'archivedAt': archivedAt,
  };
}

class EntryRecord {
  const EntryRecord({
    required this.id,
    required this.customerId,
    required this.type,
    required this.amountKobo,
    required this.effectKobo,
    required this.note,
    required this.recordedAt,
    required this.createdAt,
    required this.reversesEntryId,
    required this.correctsEntryId,
  });

  final String id;
  final String customerId;
  final String type;
  final int amountKobo;
  final int effectKobo;
  final String? note;
  final int recordedAt;
  final int createdAt;
  final String? reversesEntryId;
  final String? correctsEntryId;

  Map<String, Object?> toJson() => {
    'id': id,
    'customerId': customerId,
    'type': type,
    'amountKobo': amountKobo,
    'effectKobo': effectKobo,
    'note': note,
    'recordedAt': recordedAt,
    'createdAt': createdAt,
    'reversesEntryId': reversesEntryId,
    'correctsEntryId': correctsEntryId,
  };
}

/// A validated book. Construct it with [BookFile.parse] or from the database
/// with the exporter; both paths run the same checks.
class BookFile {
  BookFile({
    required this.exportedAt,
    required this.schemaVersion,
    required this.shop,
    required List<CustomerRecord> customers,
    required List<EntryRecord> entries,
  }) : customers = List.unmodifiable(customers),
       entries = List.unmodifiable(entries) {
    _validate();
  }

  final int exportedAt;
  final int schemaVersion;
  final ShopRecord shop;
  final List<CustomerRecord> customers;
  final List<EntryRecord> entries;

  Map<String, Object?> contentJson() => {
    'shop': shop.toJson(),
    'customers': [for (final c in customers) c.toJson()],
    'entries': [for (final e in entries) e.toJson()],
  };

  /// SHA-256 of the canonical content. Two books with the same records have
  /// the same hash, whatever their export time.
  String get contentSha256 =>
      sha256.convert(utf8.encode(_canonical(contentJson()))).toString();

  String encode() => const JsonEncoder.withIndent(' ').convert({
    'format': bookFormat,
    'version': bookFormatVersion,
    'exportedAt': exportedAt,
    'schemaVersion': schemaVersion,
    'contentSha256': contentSha256,
    'content': contentJson(),
  });

  /// Balance per customer, from entries. Used to reconcile a restore.
  Map<String, int> balances() {
    final out = {for (final c in customers) c.id: 0};
    for (final e in entries) {
      out[e.customerId] = out[e.customerId]! + e.effectKobo;
    }
    return out;
  }

  int get owedToShopKobo =>
      balances().values.where((b) => b > 0).fold(0, (a, b) => a + b);

  int? get newestEntryCreatedAt => entries.isEmpty
      ? null
      : entries.map((e) => e.createdAt).reduce((a, b) => a > b ? a : b);

  /// Parses and validates a book file. Throws [BookFileException] with a
  /// message the owner can act on; nothing is written anywhere.
  static BookFile parse(List<int> bytes) {
    if (bytes.isEmpty) throw const BookFileException('The file is empty.');
    if (bytes.length > maxBookFileBytes) {
      throw const BookFileException(
        'The file is too large to be a RemindAm book.',
      );
    }
    final Object? root;
    try {
      root = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const BookFileException(
        'This is not a RemindAm book file, or it is damaged or incomplete.',
      );
    }
    final r = _map(root, 'file');
    if (r['format'] != bookFormat) {
      throw const BookFileException('This is not a RemindAm book file.');
    }
    final version = r['version'];
    if (version is! int || version > bookFormatVersion) {
      throw const BookFileException(
        'This book was saved by a newer RemindAm. Update the app, then try again.',
      );
    }
    if (version < 1) {
      throw const BookFileException('This book file version is not supported.');
    }
    final content = _map(r['content'], 'content');
    final book = BookFile(
      exportedAt: _int(r['exportedAt'], 'exportedAt'),
      schemaVersion: _int(r['schemaVersion'], 'schemaVersion'),
      shop: _shop(_map(content['shop'], 'shop')),
      customers: [
        for (final c in _list(content['customers'], 'customers'))
          _customer(_map(c, 'customer')),
      ],
      entries: [
        for (final e in _list(content['entries'], 'entries'))
          _entry(_map(e, 'entry')),
      ],
    );
    if (r['contentSha256'] != book.contentSha256) {
      throw const BookFileException(
        'The file has been changed or is incomplete. Its records do not match its checksum.',
      );
    }
    return book;
  }

  void _validate() {
    _id(shop.id);
    _name(shop.name);
    final customerIds = <String>{};
    for (final c in customers) {
      _id(c.id);
      _name(c.name);
      if (c.shopId != shop.id) {
        throw BookFileException('Customer ${c.id} belongs to another shop.');
      }
      if (!customerIds.add(c.id)) {
        throw BookFileException('Customer ${c.id} appears twice.');
      }
    }
    final byId = <String, EntryRecord>{};
    for (final e in entries) {
      _id(e.id);
      if (byId.containsKey(e.id)) {
        throw BookFileException('Entry ${e.id} appears twice.');
      }
      byId[e.id] = e;
      if (!customerIds.contains(e.customerId)) {
        throw BookFileException('Entry ${e.id} points to a missing customer.');
      }
      if (e.amountKobo < 1 || e.amountKobo > maxEntryKobo) {
        throw BookFileException(
          'Entry ${e.id} has an amount outside the allowed range.',
        );
      }
      if ((e.note?.length ?? 0) > 200) {
        throw BookFileException('Entry ${e.id} has a note that is too long.');
      }
      switch (e.type) {
        case 'credit'
            when e.effectKobo == e.amountKobo && e.reversesEntryId == null:
        case 'paid'
            when e.effectKobo == -e.amountKobo && e.reversesEntryId == null:
        case 'reversal' when e.reversesEntryId != null:
          break;
        default:
          throw BookFileException(
            'Entry ${e.id} is not a valid credit, payment or correction.',
          );
      }
    }
    final reversed = <String>{};
    for (final e in entries) {
      if (e.type == 'reversal') {
        final o = byId[e.reversesEntryId];
        if (o == null ||
            o.type == 'reversal' ||
            o.customerId != e.customerId ||
            o.amountKobo != e.amountKobo ||
            o.effectKobo != -e.effectKobo) {
          throw BookFileException(
            'Correction ${e.id} does not match the entry it cancels.',
          );
        }
        if (!reversed.add(o.id)) {
          throw BookFileException('Entry ${o.id} is cancelled twice.');
        }
      }
      if (e.correctsEntryId != null && !byId.containsKey(e.correctsEntryId)) {
        throw BookFileException('Entry ${e.id} corrects a missing entry.');
      }
    }
  }
}

class BookFileException implements Exception {
  const BookFileException(this.message);
  final String message;
  @override
  String toString() => 'BookFileException: $message';
}

// ------------------------------------------------------------- helpers

String _canonical(Object? v) {
  if (v is Map) {
    final keys = v.keys.cast<String>().toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${_canonical(v[k])}').join(',')}}';
  }
  if (v is List) return '[${v.map(_canonical).join(',')}]';
  return jsonEncode(v);
}

Never _bad(String what) => throw BookFileException(
  'The book file is damaged: $what is missing or wrong.',
);

Map<String, Object?> _map(Object? v, String what) =>
    v is Map<String, Object?> ? v : _bad(what);
List<Object?> _list(Object? v, String what) =>
    v is List<Object?> ? v : _bad(what);

// Times must fall between 2020 and 2100; anything else is corrupt.
const _minTime = 1577836800000;
const _maxTime = 4102444800000;

int _int(Object? v, String what) => v is int ? v : _bad(what);
int _time(Object? v, String what) {
  final t = _int(v, what);
  return (t >= _minTime && t <= _maxTime) ? t : _bad(what);
}

String _str(Object? v, String what) => v is String ? v : _bad(what);
String? _optStr(Object? v, String what) => v == null ? null : _str(v, what);
int? _optTime(Object? v, String what) => v == null ? null : _time(v, what);

void _id(String id) {
  if (id.isEmpty || id.length > 64) {
    throw const BookFileException('The book file has an invalid record ID.');
  }
}

void _name(String name) {
  if (name.trim().isEmpty || name.length > 80) {
    throw const BookFileException(
      'The book file has a missing or overlong name.',
    );
  }
}

ShopRecord _shop(Map<String, Object?> m) => ShopRecord(
  id: _str(m['id'], 'shop id'),
  ownerId: _optStr(m['ownerId'], 'shop owner'),
  name: _str(m['name'], 'shop name'),
  phone: _optStr(m['phone'], 'shop phone'),
  createdAt: _time(m['createdAt'], 'shop createdAt'),
  updatedAt: _time(m['updatedAt'], 'shop updatedAt'),
  version: _int(m['version'], 'shop version'),
);

CustomerRecord _customer(Map<String, Object?> m) => CustomerRecord(
  id: _str(m['id'], 'customer id'),
  shopId: _str(m['shopId'], 'customer shop'),
  name: _str(m['name'], 'customer name'),
  phone: _optStr(m['phone'], 'customer phone'),
  createdAt: _time(m['createdAt'], 'customer createdAt'),
  updatedAt: _time(m['updatedAt'], 'customer updatedAt'),
  version: _int(m['version'], 'customer version'),
  archivedAt: _optTime(m['archivedAt'], 'customer archivedAt'),
);

EntryRecord _entry(Map<String, Object?> m) => EntryRecord(
  id: _str(m['id'], 'entry id'),
  customerId: _str(m['customerId'], 'entry customer'),
  type: _str(m['type'], 'entry type'),
  amountKobo: _int(m['amountKobo'], 'entry amount'),
  effectKobo: _int(m['effectKobo'], 'entry effect'),
  note: _optStr(m['note'], 'entry note'),
  recordedAt: _time(m['recordedAt'], 'entry recordedAt'),
  createdAt: _time(m['createdAt'], 'entry createdAt'),
  reversesEntryId: _optStr(m['reversesEntryId'], 'entry reversal link'),
  correctsEntryId: _optStr(m['correctsEntryId'], 'entry correction link'),
);
