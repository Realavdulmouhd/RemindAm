/// Money is stored and calculated as whole kobo in a 64-bit integer.
/// 100 kobo = ₦1. Binary floating point is never used for money.
library;

/// Largest amount a single entry may carry: ₦100,000,000.00.
///
/// Chosen to sit far above any plausible shop credit while keeping every
/// value, and any realistic sum of values, well inside JavaScript's safe
/// integer range (2^53 - 1) for the statement website.
const int maxEntryKobo = 10000000000;

/// Why an amount was rejected. The UI maps these to friendly messages.
enum AmountError { empty, invalidFormat, tooManyDecimals, zero, tooLarge }

/// Result of parsing a typed amount: either [kobo] or [error] is set.
class ParsedAmount {
  const ParsedAmount.ok(int this.kobo) : error = null;
  const ParsedAmount.fail(AmountError this.error) : kobo = null;

  final int? kobo;
  final AmountError? error;

  bool get isValid => kobo != null;
}

final RegExp _grouped = RegExp(r'^\d{1,3}(,\d{3})+$');
final RegExp _plain = RegExp(r'^\d+$');

/// Parses what an owner typed, such as "1250.5", "1,250.50" or "₦4,500".
///
/// Rules: positive only, at most two decimal places, commas allowed only as
/// correct thousands separators, at most [maxEntryKobo]. Credit or payment
/// direction comes from the entry type, never from a minus sign.
ParsedAmount parseNairaToKobo(String input) {
  var text = input.trim().replaceAll(' ', '');
  if (text.startsWith('₦')) text = text.substring(1);
  if (text.isEmpty) return const ParsedAmount.fail(AmountError.empty);

  final parts = text.split('.');
  if (parts.length > 2) {
    return const ParsedAmount.fail(AmountError.invalidFormat);
  }
  final whole = parts[0];
  final fraction = parts.length == 2 ? parts[1] : '';

  if (whole.isEmpty && fraction.isEmpty) {
    return const ParsedAmount.fail(AmountError.invalidFormat);
  }
  if (whole.isNotEmpty &&
      !_plain.hasMatch(whole) &&
      !_grouped.hasMatch(whole)) {
    return const ParsedAmount.fail(AmountError.invalidFormat);
  }
  if (parts.length == 2 && fraction.isEmpty) {
    // "500." is a typing slip; treat it as 500.
  } else if (fraction.isNotEmpty && !_plain.hasMatch(fraction)) {
    return const ParsedAmount.fail(AmountError.invalidFormat);
  }
  if (fraction.length > 2) {
    return const ParsedAmount.fail(AmountError.tooManyDecimals);
  }

  final digits = whole.replaceAll(',', '');
  // Reject before int.parse can overflow: ₦100,000,000 has 9 digits.
  final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
  if (trimmed.length > 9) return const ParsedAmount.fail(AmountError.tooLarge);

  final naira = trimmed.isEmpty ? 0 : int.parse(trimmed);
  final kobo = naira * 100 + int.parse(fraction.padRight(2, '0'));

  if (kobo == 0) return const ParsedAmount.fail(AmountError.zero);
  if (kobo > maxEntryKobo) return const ParsedAmount.fail(AmountError.tooLarge);
  return ParsedAmount.ok(kobo);
}

/// Formats kobo for Nigerian readers: ₦4,500 or ₦1,250.50.
///
/// Kobo are shown only when non-zero, unless [alwaysShowKobo] is set.
/// Negative values (a customer holding credit with the shop) use a true
/// minus sign so they are never mistaken for a hyphenated label.
String formatKobo(int kobo, {bool alwaysShowKobo = false}) {
  final negative = kobo < 0;
  final abs = negative ? -kobo : kobo;
  final naira = abs ~/ 100;
  final rest = abs % 100;

  final raw = naira.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) buffer.write(',');
    buffer.write(raw[i]);
  }
  final koboPart = (rest != 0 || alwaysShowKobo)
      ? '.${rest.toString().padLeft(2, '0')}'
      : '';
  return '${negative ? '−' : ''}₦$buffer$koboPart';
}
