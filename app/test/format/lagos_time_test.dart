import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/format/lagos_time.dart';

void main() {
  test('UTC late evening is the next day in Lagos', () {
    expect(
      formatLagosDateTime(DateTime.utc(2026, 11, 30, 23, 30)),
      '1 Dec 2026, 00:30',
    );
  });

  test('a local time from another zone converts through UTC', () {
    // 05:00 in Almaty (UTC+5) is 00:00 UTC, which is 01:00 in Lagos.
    final almaty = DateTime.utc(2026, 11, 30, 0).toLocal();
    expect(formatLagosDateTime(almaty), '30 Nov 2026, 01:00');
  });

  test('no daylight saving shift in mid-year', () {
    expect(
      formatLagosDateTime(DateTime.utc(2026, 7, 1, 12)),
      '1 Jul 2026, 13:00',
    );
  });
}
