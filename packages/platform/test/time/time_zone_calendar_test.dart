import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a clock somewhere else turns into the moment it shows, and back', () {
    const zone = 'America/New_York';
    // Winter and summer time.
    for (final (clock, instant) in [
      (DateTime(2026, 1, 10, 19, 30), DateTime.utc(2026, 1, 11, 0, 30)),
      (DateTime(2026, 7, 10, 19, 30), DateTime.utc(2026, 7, 10, 23, 30)),
    ]) {
      final at = timeZoneClockInstant(clock, zone);
      expect(at.isAtSameMomentAs(instant), isTrue);
      final there = timeZoneCalendarDateAtInstant(at, zone);
      expect((there.day, there.hour, there.minute), (10, 19, 30));
    }
  });
}
