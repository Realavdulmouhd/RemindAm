import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/money/kobo.dart';

void main() {
  group('parseNairaToKobo accepts', () {
    final cases = <String, int>{
      '1250.50': 125050,
      '1,250.50': 125050,
      '₦1,250.50': 125050,
      ' 4500 ': 450000,
      '4,500': 450000,
      '0.01': 1,
      '.5': 50,
      '500.': 50000,
      '0.1': 10,
      '1,000,000': 100000000,
      '100,000,000': maxEntryKobo,
      '100000000.00': maxEntryKobo,
      '007': 700,
    };
    cases.forEach((input, kobo) {
      test('"$input" as $kobo kobo', () {
        final r = parseNairaToKobo(input);
        expect(r.error, isNull);
        expect(r.kobo, kobo);
      });
    });
  });

  group('parseNairaToKobo rejects', () {
    final cases = <String, AmountError>{
      '': AmountError.empty,
      '   ': AmountError.empty,
      '₦': AmountError.empty,
      '0': AmountError.zero,
      '0.00': AmountError.zero,
      '-500': AmountError.invalidFormat,
      '1.2.3': AmountError.invalidFormat,
      '12a': AmountError.invalidFormat,
      '1,25': AmountError.invalidFormat,
      '12,50.00': AmountError.invalidFormat,
      '1e5': AmountError.invalidFormat,
      '.': AmountError.invalidFormat,
      '1.234': AmountError.tooManyDecimals,
      '100000000.01': AmountError.tooLarge,
      '999999999999999999999999': AmountError.tooLarge,
    };
    cases.forEach((input, error) {
      test('"$input" with $error', () {
        final r = parseNairaToKobo(input);
        expect(r.kobo, isNull);
        expect(r.error, error);
      });
    });
  });

  group('formatKobo', () {
    test('whole naira hides kobo', () {
      expect(formatKobo(450000), '₦4,500');
    });
    test('shows kobo when present', () {
      expect(formatKobo(125050), '₦1,250.50');
      expect(formatKobo(1), '₦0.01');
    });
    test('alwaysShowKobo pads zeros', () {
      expect(formatKobo(450000, alwaysShowKobo: true), '₦4,500.00');
    });
    test('zero means settled', () {
      expect(formatKobo(0), '₦0');
    });
    test('negative balance keeps its sign', () {
      expect(formatKobo(-50000), '−₦500');
    });
    test('largest entry formats exactly', () {
      expect(formatKobo(maxEntryKobo), '₦100,000,000');
    });
    test('round trip through parse', () {
      for (final kobo in [1, 99, 100, 125050, 450000, maxEntryKobo]) {
        final text = formatKobo(kobo).replaceAll('−', '');
        expect(parseNairaToKobo(text).kobo, kobo);
      }
    });
  });
}
