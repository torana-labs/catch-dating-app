import 'package:catch_connections/domain/swipe_window.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('swipe window helpers', () {
    test('calculates the closing time 24 hours after the event ends', () {
      final endTime = DateTime(2026, 4, 20, 8);
      final event = buildEvent(
        startTime: endTime.subtract(const Duration(hours: 1)),
        endTime: endTime,
      );

      expect(swipeWindowClosesAt(event), DateTime(2026, 4, 21, 8));
    });

    test('is open only from the end of an event until the window closes', () {
      final now = DateTime(2026, 4, 22, 12);
      final openEvent = buildEvent(
        id: 'open',
        startTime: now.subtract(const Duration(hours: 3)),
        endTime: now.subtract(const Duration(hours: 2)),
      );
      final upcomingRun = buildEvent(
        id: 'upcoming',
        startTime: now.add(const Duration(hours: 2)),
        endTime: now.add(const Duration(hours: 3)),
      );
      final closedRun = buildEvent(
        id: 'closed',
        startTime: now.subtract(const Duration(hours: 30)),
        endTime: now.subtract(const Duration(hours: 29)),
      );

      expect(hasOpenSwipeWindow(openEvent, now: now), isTrue);
      expect(hasOpenSwipeWindow(upcomingRun, now: now), isFalse);
      expect(hasOpenSwipeWindow(closedRun, now: now), isFalse);
    });
  });
}
