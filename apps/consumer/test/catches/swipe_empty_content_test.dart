import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/catches/swipe_empty_content.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('swipeEmptyReason', () {
    test('explains that Catches opens after the event ends', () {
      final event = buildEvent();
      final content = swipeEmptyReason(
        l10n: _l10n,
        event: event,
        currentUserParticipation: buildEventParticipation(
          event: event,
          uid: 'runner-1',
          status: EventParticipationStatus.attended,
        ),
      );

      expect(content.title, 'Event in progress');
      expect(
        (content as CatchEmptyLocked).message,
        'After the event, you have 24 hours to pick people you’d like to see again.',
      );
    });

    test('explains when the user did not attend the event', () {
      final endedAt = DateTime.now().subtract(const Duration(hours: 3));
      final event = buildEvent(
        startTime: endedAt.subtract(const Duration(hours: 1)),
        endTime: endedAt,
        checkedInCount: 1,
      );
      final content = swipeEmptyReason(
        l10n: _l10n,
        event: event,
        currentUserParticipation: buildEventParticipation(
          event: event,
          uid: 'runner-1',
        ),
      );

      expect(content.title, 'Picks aren’t available');
      expect(
        (content as CatchEmptyLocked).message,
        'You can pick people from events you checked in to.',
      );
    });

    test('explains when the catch window has closed', () {
      final endedAt = DateTime.now().subtract(const Duration(hours: 26));
      final event = buildEvent(
        startTime: endedAt.subtract(const Duration(hours: 1)),
        endTime: endedAt,
      );
      final content = swipeEmptyReason(
        l10n: _l10n,
        event: event,
        currentUserParticipation: buildEventParticipation(
          event: event,
          uid: 'runner-1',
          status: EventParticipationStatus.attended,
        ),
      );

      expect(content.title, 'Picks have closed');
    });

    test('says everyone has been seen while the window is open', () {
      final endedAt = DateTime.now().subtract(const Duration(hours: 2));
      final event = buildEvent(
        startTime: endedAt.subtract(const Duration(hours: 1)),
        endTime: endedAt,
      );
      final content = swipeEmptyReason(
        l10n: _l10n,
        event: event,
        currentUserParticipation: buildEventParticipation(
          event: event,
          uid: 'runner-1',
          status: EventParticipationStatus.attended,
        ),
      );

      expect(content, isA<CatchEmptyAllClear>());
      expect(content.title, 'You’ve seen everyone from this event');
    });
  });
}
