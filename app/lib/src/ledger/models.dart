/// Plain types the UI reads. They never expose Drift row classes directly.
library;

enum EntryType {
  credit,
  paid,
  reversal;

  static EntryType parse(String s) => EntryType.values.byName(s);
}

class Shop {
  const Shop({required this.id, required this.name, this.phone});
  final String id;
  final String name;
  final String? phone;
}

class CustomerSummary {
  const CustomerSummary({
    required this.id,
    required this.name,
    required this.phone,
    required this.balanceKobo,
    required this.entryCount,
    required this.lastRecordedAt,
  });

  final String id;
  final String name;
  final String? phone;

  /// Positive: owes the shop. Zero: settled. Negative: holds credit.
  final int balanceKobo;
  final int entryCount;
  final DateTime? lastRecordedAt;
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.customerId,
    required this.type,
    required this.amountKobo,
    required this.effectKobo,
    required this.note,
    required this.recordedAt,
    required this.reversesEntryId,
    required this.correctsEntryId,
    required this.reversedBy,
  });

  final String id;
  final String customerId;
  final EntryType type;
  final int amountKobo;
  final int effectKobo;
  final String? note;
  final DateTime recordedAt;
  final String? reversesEntryId;
  final String? correctsEntryId;

  /// ID of the reversal that cancels this entry, if any.
  final String? reversedBy;

  bool get isReversed => reversedBy != null;

  /// Only an original credit or payment that is not yet reversed can be
  /// corrected. A reversal itself cannot be reversed; to undo a mistaken
  /// correction, record a new entry.
  bool get canCorrect => type != EntryType.reversal && !isReversed;
}

class ShopTotals {
  const ShopTotals({
    required this.owedToShopKobo,
    required this.customerCreditKobo,
  });

  /// Sum of positive balances only.
  final int owedToShopKobo;

  /// Sum of negative balances, as a positive number.
  final int customerCreditKobo;
}

class LedgerException implements Exception {
  const LedgerException(this.message);
  final String message;
  @override
  String toString() => 'LedgerException: $message';
}
