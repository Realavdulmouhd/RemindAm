import '../format/lagos_time.dart';
import '../money/kobo.dart';

/// What a customer's balance allows: a payment reminder, a note that they
/// hold credit, or nothing because the account is settled.
enum ReminderKind { owes, holdsCredit, settled }

ReminderKind reminderKindFor(int balanceKobo) => balanceKobo > 0
    ? ReminderKind.owes
    : balanceKobo < 0
    ? ReminderKind.holdsCredit
    : ReminderKind.settled;

/// A link to the customer's statement and when the cloud copy was updated.
class StatementLink {
  const StatementLink({required this.url, required this.updatedAt});
  final String url;
  final DateTime updatedAt;
}

/// The default message the owner sees, edits and chooses to send. Plain and
/// polite: it states the balance on a date, offers the statement if there is
/// one, and invites a correction. It never says "overdue": RemindAm has no
/// due dates.
String draftReminder({
  required String customerName,
  required String shopName,
  required int balanceKobo,
  required DateTime asOf,
  StatementLink? statement,
}) {
  final date = formatLagosLongDate(asOf);
  final amount = formatKobo(balanceKobo.abs());
  final first = customerName.trim().split(RegExp(r'\s+')).first;
  final greeting = 'Hello $first, this is $shopName.';
  final link = statement == null
      ? ''
      : ' You can see your statement here: ${statement.url} '
            '(updated ${formatLagosDateTime(statement.updatedAt)}).';
  return switch (reminderKindFor(balanceKobo)) {
    ReminderKind.owes =>
      '$greeting Your balance with us is $amount as of $date.$link '
          'If anything looks wrong, please reply. Thank you.',
    ReminderKind.holdsCredit =>
      '$greeting You have $amount credit with us as of $date.$link Thank you.',
    ReminderKind.settled =>
      '$greeting Your account with us is settled as of $date. Thank you.',
  };
}

/// The wa.me address for [e164] (with or without the plus) and [message].
/// The message is percent-encoded as UTF-8, so ₦, accents and new lines
/// arrive intact.
Uri whatsAppUri(String e164, String message) {
  final digits = e164.replaceAll('+', '');
  return Uri.parse(
    'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
  );
}
