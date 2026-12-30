import 'package:catch_events/events.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_test_support/events/guest_event_card_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the stored card', () {
    final card = GuestEventCard.fromData(guestEventCardData())!;

    expect(card.eventId, 'event-1');
    expect(card.title, 'Sunday run');
    expect(card.activityKind, ActivityKind.pickleball);
    expect(card.pace, PaceLevel.easy);
    expect(card.published, isTrue);
    expect(card.locationName, 'Court 3');
    expect(card.effectiveStartingPointLat, 12.9);
    expect(card.endTime!.difference(card.startTime), const Duration(hours: 1));
  });

  test('an unnamed event gets the derived title an event gets', () {
    final card = GuestEventCard.fromData(guestEventCardData(name: ''))!;

    expect(
      card.title,
      eventLegacyDerivedTitle(
        startTime: card.startTime,
        eventFormat: card.eventFormat,
      ),
    );
  });

  test('a cancelled event reads as cancelled', () {
    final card = GuestEventCard.fromData(
      guestEventCardData(status: 'cancelled'),
    )!;

    expect(card.isCancelled, isTrue);
  });

  test('a missing or malformed card reads as none', () {
    expect(GuestEventCard.fromData(null), isNull);
    expect(GuestEventCard.fromData({'eventId': 'event-1'}), isNull);
  });
}
