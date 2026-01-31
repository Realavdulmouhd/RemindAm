/// Turns a phone number as people type it into the international form
/// WhatsApp links need, for example "0803 123 4567" -> "+2348031234567".
///
/// Nigerian mobile numbers are accepted as 0XXXXXXXXXX, XXXXXXXXXX,
/// 234XXXXXXXXXX, +234XXXXXXXXXX or 00234XXXXXXXXXX, where the ten
/// national digits start with 7, 8 or 9. Numbers from other countries must
/// start with + and the country code. Anything else returns null.
String? normalisePhoneForWhatsApp(String? input) {
  if (input == null) return null;
  var s = input.trim().replaceAll(RegExp(r'[\s().\-]'), '');
  if (s.isEmpty) return null;
  if (s.startsWith('00')) s = '+${s.substring(2)}';

  final national = switch (s) {
    _ when RegExp(r'^\+234\d{10}$').hasMatch(s) => s.substring(4),
    _ when RegExp(r'^234\d{10}$').hasMatch(s) => s.substring(3),
    _ when RegExp(r'^0\d{10}$').hasMatch(s) => s.substring(1),
    _ when RegExp(r'^\d{10}$').hasMatch(s) => s,
    _ => null,
  };
  if (national != null) {
    return RegExp(r'^[789]\d{9}$').hasMatch(national) ? '+234$national' : null;
  }
  // Another country: E.164 allows up to 15 digits after the plus.
  if (RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(s) && !s.startsWith('+234')) {
    return s;
  }
  return null;
}
