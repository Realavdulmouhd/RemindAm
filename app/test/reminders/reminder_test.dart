import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/reminders/phone_number.dart';
import 'package:remindam/src/reminders/reminder_message.dart';

void main() {
  group('phone numbers for WhatsApp', () {
    final accepted = {
      '0803 123 4567': '+2348031234567',
      '08031234567': '+2348031234567',
      '8031234567': '+2348031234567',
      '2348031234567': '+2348031234567',
      '+234 803 123 4567': '+2348031234567',
      '+234  803 123 4567': '+2348031234567',
      '00234-803-123-4567': '+2348031234567',
      '0907.555.0000': '+2349075550000',
      '0701 234 5678': '+2347012345678',
      '+44 7700 900123': '+447700900123',
      '+1 (415) 555-0100': '+14155550100',
    };
    accepted.forEach((input, e164) {
      test('"$input"', () => expect(normalisePhoneForWhatsApp(input), e164));
    });

    final refused = [
      null,
      '',
      '   ',
      'call me',
      '0803 123 456',
      '080312345678',
      '01 234 5678',
      '+234 103 123 4567',
      '+2348031234',
      '+0123456789',
      '12345',
    ];
    for (final input in refused) {
      test(
        'refuses "$input"',
        () => expect(normalisePhoneForWhatsApp(input), isNull),
      );
    }
  });

  group('reminder text', () {
    final asOf = DateTime.utc(2026, 11, 30, 9);

    test('owes: states the balance and date and invites a correction', () {
      final m = draftReminder(
        customerName: 'Amina Bello',
        shopName: 'Musa Stores',
        balanceKobo: 450000,
        asOf: asOf,
      );
      expect(
        m,
        'Hello Amina, this is Musa Stores. Your balance with us is ₦4,500 as of 30 November 2026. '
        'If anything looks wrong, please reply. Thank you.',
      );
      expect(m.toLowerCase(), isNot(contains('overdue')));
    });

    test('kobo stay exact', () {
      final m = draftReminder(
        customerName: 'Ada',
        shopName: 'S',
        balanceKobo: 125050,
        asOf: asOf,
      );
      expect(m, contains('₦1,250.50'));
    });

    test('customer holding credit is told so, without asking for money', () {
      final m = draftReminder(
        customerName: 'Grace',
        shopName: 'S',
        balanceKobo: -50000,
        asOf: asOf,
      );
      expect(m, contains('You have ₦500 credit with us'));
      expect(m, isNot(contains('balance with us is')));
    });

    test('settled', () {
      expect(
        draftReminder(
          customerName: 'Ibrahim',
          shopName: 'S',
          balanceKobo: 0,
          asOf: asOf,
        ),
        contains('settled'),
      );
    });

    test('statement link carries its last-updated time', () {
      final m = draftReminder(
        customerName: 'Amina',
        shopName: 'S',
        balanceKobo: 450000,
        asOf: asOf,
        statement: StatementLink(
          url: 'https://remindam.pages.dev/s/#abc',
          updatedAt: DateTime.utc(2026, 11, 30, 8, 5),
        ),
      );
      expect(
        m,
        contains(
          'https://remindam.pages.dev/s/#abc (updated 30 Nov 2026, 09:05)',
        ),
      );
    });

    test('Lagos date: late UTC evening is the next day', () {
      final m = draftReminder(
        customerName: 'A',
        shopName: 'S',
        balanceKobo: 1,
        asOf: DateTime.utc(2026, 11, 30, 23, 30),
      );
      expect(m, contains('1 December 2026'));
    });
  });

  group('wa.me address', () {
    test('uses digits only and encodes the message as UTF-8', () {
      final uri = whatsAppUri('+2348031234567', 'Balance ₦4,500 & thanks\nBye');
      expect(
        uri.toString(),
        'https://wa.me/2348031234567?text=Balance%20%E2%82%A64%2C500%20%26%20thanks%0ABye',
      );
      expect(uri.queryParameters['text'], 'Balance ₦4,500 & thanks\nBye');
    });

    test('a link inside the message survives encoding', () {
      final uri = whatsAppUri(
        '+2348031234567',
        'See https://remindam.pages.dev/s/#tok?x=1',
      );
      expect(
        uri.queryParameters['text'],
        'See https://remindam.pages.dev/s/#tok?x=1',
      );
      expect(
        uri.fragment,
        isEmpty,
        reason: 'the # is encoded, not a fragment of the wa.me link',
      );
    });
  });
}
