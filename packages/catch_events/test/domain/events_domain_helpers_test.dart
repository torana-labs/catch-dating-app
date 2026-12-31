import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_constraints.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/women_led.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventConstraints.maxForGender', () {
    const constraints = EventConstraints(maxMen: 8, maxWomen: 10);

    test('returns the configured cap for men', () {
      expect(constraints.maxForGender(Gender.man), 8);
    });

    test('returns the configured cap for women', () {
      expect(constraints.maxForGender(Gender.woman), 10);
    });

    test('returns null for uncapped genders', () {
      expect(constraints.maxForGender(Gender.nonBinary), isNull);
      expect(constraints.maxForGender(Gender.other), isNull);
    });
  });

  group('Event derived helpers', () {
    test(
      'women-led reads what was declared and whether an admin locked it',
      () {
        expect(WomenLed.fromField(null), isNull);
        expect(
          WomenLed.fromField({
            'value': true,
            'setByUid': 'host-1',
            'setByRole': 'owner',
            'lockedByAdmin': false,
          }),
          const WomenLed(value: true),
        );
        expect(
          WomenLed.fromField({'value': null, 'lockedByAdmin': true}),
          const WomenLed(lockedByAdmin: true),
        );
      },
    );

    test('a limit counts every man, whoever he likes, and held places', () {
      Event event({
        Map<String, int> genderCounts = const {},
        Map<String, int> heldForPairs = const {},
        List<String> fullGenders = const [],
      }) => buildEvent(
        constraints: const EventConstraints(maxMen: 2),
        genderCounts: genderCounts,
        // The groups say one straight man; the limit reads genders alone.
        cohortCounts: const {EventCohortIds.menInterestedInWomen: 1},
        fullGenders: fullGenders,
      ).copyWith(crossPathsPairHeldGenderCounts: heldForPairs);

      expect(
        event(genderCounts: {'man': 2, 'woman': 5}).isFullForGender(Gender.man),
        isTrue,
      );
      expect(
        event(
          genderCounts: {'man': 1},
          heldForPairs: {'man': 1},
        ).isFullForGender(Gender.man),
        isTrue,
      );
      final room = event(genderCounts: {'man': 1, 'woman': 5});
      expect(room.isFullForGender(Gender.man), isFalse);
      expect(room.isFullForGender(Gender.woman), isFalse);
      expect(room.isFullForGender(Gender.nonBinary), isFalse);
      expect(room.isFullForGender(null), isFalse);
      // A guest reads the public copy, which has no counts.
      expect(event(fullGenders: ['man']).isFullForGender(Gender.man), isTrue);
    });

    test('spots remaining never drops below zero', () {
      final event = Event(
        id: 'event-1',
        organizerId: 'club-1',
        startTime: DateTime.now().add(const Duration(hours: 1)),
        endTime: DateTime.now().add(const Duration(hours: 2)),
        meetingPoint: 'Carter Road',
        meetingLocation: const EventMeetingLocation(
          name: 'Carter Road',
          latitude: 19.0608,
          longitude: 72.8365,
        ),
        startingPointLat: 19.0608,
        startingPointLng: 72.8365,
        distanceKm: 5,
        pace: PaceLevel.easy,
        capacityLimit: 2,
        description: 'A event',
        priceInPaise: 0,
        bookedCount: 3,
      );

      expect(event.spotsRemaining, 0);
    });
  });
}
