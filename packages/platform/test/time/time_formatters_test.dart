import 'dart:convert';

import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTimeFormatters', () {
    test('a span follows the event’s clock, not this phone’s', () {
      DateTime at(String zone, DateTime utc) =>
          timeZoneCalendarDateAtInstant(utc, zone);
      // The test's own zone is one of these at most.
      for (final (zone, offset) in const [
        ('America/Los_Angeles', -8),
        ('Asia/Kolkata', 5),
        ('Pacific/Auckland', 13),
      ]) {
        final start = at(zone, DateTime.utc(2026, 12, 12, 20 - offset));
        final minutes = start.minute;
        expect(
          AppTimeFormatters.timeSpan(
            start,
            at(zone, DateTime.utc(2026, 12, 12, 23 - offset)),
          ),
          minutes == 0 ? '8:00 to 11:00 PM' : '8:30 to 11:30 PM',
          reason: zone,
        );
        expect(
          AppTimeFormatters.timeSpan(
            start,
            at(zone, DateTime.utc(2026, 12, 13, 18 - offset)),
          ),
          minutes == 0
              ? '8:00 PM to Sun 13 Dec, 6:00 PM'
              : '8:30 PM to Sun 13 Dec, 6:30 PM',
          reason: zone,
        );
      }
    });

    // The website is held to the same list (packages/web-data/src/dates.test.ts).
    test('writes the dates the apps and the website share', () {
      const writers = <String, String Function(DateTime)>{
        'shortMonth': AppTimeFormatters.shortMonth,
        'longMonth': AppTimeFormatters.longMonth,
        'shortWeekday': AppTimeFormatters.shortWeekday,
        'longWeekday': AppTimeFormatters.longWeekday,
        'weekdayDayMonth': AppTimeFormatters.weekdayDayMonth,
        'longDate': AppTimeFormatters.longDate,
        'monthDay': AppTimeFormatters.monthDay,
        'monthDayLong': AppTimeFormatters.monthDayLong,
        'monthDayTime': AppTimeFormatters.monthDayTime,
        'monthDayYear': AppTimeFormatters.monthDayYear,
        'time': AppTimeFormatters.time,
        'clock': AppTimeFormatters.clock,
        'dateTime': AppTimeFormatters.dateTime,
      };
      final list =
          jsonDecode(
                repoFile(
                  'packages/web-data/src/dates.examples.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final examples = (list['examples'] as List).cast<Map<String, dynamic>>();
      expect(examples, isNotEmpty);
      for (final example in examples) {
        final at = DateTime.parse(example['at'] as String);
        expect({
          'at': example['at'],
          for (final MapEntry(:key, :value) in writers.entries) key: value(at),
        }, example);
      }
    });

    test('writes the spans the apps and the website share', () {
      final list =
          jsonDecode(
                repoFile(
                  'packages/web-data/src/dates.examples.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final spans = (list['spans'] as List).cast<Map<String, dynamic>>();
      expect(spans, isNotEmpty);
      for (final span in spans) {
        expect(
          AppTimeFormatters.timeSpan(
            DateTime.parse(span['start'] as String),
            DateTime.parse(span['end'] as String),
          ),
          span['written'],
        );
      }
    });

    test('formats shared date labels', () {
      final dateTime = DateTime(2025, 4, 23, 6, 30);

      expect(AppTimeFormatters.shortMonth(dateTime), 'Apr');
      expect(AppTimeFormatters.longMonth(dateTime), 'April');
      expect(AppTimeFormatters.shortWeekday(dateTime), 'Wed');
      expect(AppTimeFormatters.longWeekday(dateTime), 'Wednesday');
      expect(AppTimeFormatters.weekdayDayMonth(dateTime), 'Wed 23 Apr');
      expect(AppTimeFormatters.longDate(dateTime), 'Wednesday 23 Apr');
      expect(AppTimeFormatters.monthDay(dateTime), '23 Apr');
    });

    test('formats chat timestamps by age', () {
      final now = DateTime(2026, 6, 15, 12);

      expect(
        AppTimeFormatters.chatTimestamp(DateTime(2026, 6, 15, 9, 30), now: now),
        '9:30 AM',
      );
      expect(
        AppTimeFormatters.chatTimestamp(DateTime(2026, 6, 12, 9, 30), now: now),
        'Fri',
      );
      expect(
        AppTimeFormatters.chatTimestamp(DateTime(2026, 5, 31, 9, 30), now: now),
        '31 May',
      );
      expect(AppTimeFormatters.chatTimestamp(null, now: now), '');
    });

    test('formats compact Host thread recency labels', () {
      final now = DateTime(2026, 6, 15, 12);

      expect(
        AppTimeFormatters.compactRelativeTime(
          DateTime(2026, 6, 15, 11, 48),
          now: now,
        ),
        '12m',
      );
      expect(
        AppTimeFormatters.compactRelativeTime(
          DateTime(2026, 6, 15, 9),
          now: now,
        ),
        '3h',
      );
      expect(
        AppTimeFormatters.compactRelativeTime(
          DateTime(2026, 6, 13, 12),
          now: now,
        ),
        '2d',
      );
      expect(AppTimeFormatters.compactRelativeTime(null, now: now), '');
    });
  });
}
