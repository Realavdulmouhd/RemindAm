/// Shop times are shown in Africa/Lagos. Nigeria uses West Africa Time,
/// UTC+1, with no daylight saving, so a fixed offset is exact and avoids
/// shipping a time zone database. Revisit if shops outside Nigeria join.
library;

const _lagosOffset = Duration(hours: 1);
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

DateTime toLagos(DateTime t) => t.toUtc().add(_lagosOffset);

String _two(int n) => n.toString().padLeft(2, '0');

/// "30 Nov 2026, 14:05"
String formatLagosDateTime(DateTime t) {
  final l = toLagos(t);
  return '${l.day} ${_months[l.month - 1]} ${l.year}, ${_two(l.hour)}:${_two(l.minute)}';
}

/// "30 Nov 2026", for lists.
String formatLagosDate(DateTime t) {
  final l = toLagos(t);
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

const _longMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "30 November 2026", for messages to customers.
String formatLagosLongDate(DateTime t) {
  final l = toLagos(t);
  return '${l.day} ${_longMonths[l.month - 1]} ${l.year}';
}

/// "14:05" in Lagos.
String formatLagosTime(DateTime t) {
  final l = toLagos(t);
  return '${_two(l.hour)}:${_two(l.minute)}';
}
