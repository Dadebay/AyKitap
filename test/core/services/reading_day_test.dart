import 'package:aykitap/core/utils/reading_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('local reading day changes at server midnight, not phone midnight', () {
    expect(readingDayKey(DateTime.parse('2026-12-05T18:59:59Z')), '2026-12-05');
    expect(readingDayKey(DateTime.parse('2026-12-05T19:00:00Z')), '2026-12-06');
    expect(readingDayKey(DateTime.parse('2026-12-06T03:00:00+08:00')),
        '2026-12-06');
    expect(readingDayKey(DateTime.parse('2026-12-31T19:00:00Z')), '2027-01-01');
  });
}
