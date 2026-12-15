import 'package:catch_dating_app/contexts/bookings/domain/viewer_event_availability.dart';
import 'package:catch_dating_app/contexts/connections/domain/cross_paths_suggestion.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/explore/presentation/explore_cross_paths_provider.dart';
import 'package:catch_dating_app/explore/presentation/explore_feed_view_model.dart';
import 'package:catch_dating_app/explore/presentation/explore_state.dart';
import 'package:catch_test_support/events_test_helpers.dart' as events;
import 'package:catch_test_support/organizers_test_helpers.dart' as organizers;
import 'package:flutter_test/flutter_test.dart';

ExploreEventItem _item({
  required String id,
  required Organizer organizer,
  required DateTime startTime,
  ViewerEventAvailability? availability,
}) {
  final event = events.buildEvent(
    id: id,
    organizerId: organizer.id,
    startTime: startTime,
    crossPathsDiscoveryEnabled: true,
  );
  return ExploreEventItem(
    event: event.copyWith(
      meetingLocation: EventMeetingLocation(
        name: event.meetingPoint,
        latitude: 19.0608,
        longitude: 72.8365,
      ),
      startingPointLat: 19.0608,
      startingPointLng: 72.8365,
    ),
    organizer: organizer,
    availability: availability,
  );
}

CrossPathsSuggestion _suggestion({
  required String uid,
  required String eventId,
  required DateTime startTime,
}) => CrossPathsSuggestion.fromCallableData({
  'person': {
    'uid': uid,
    'name': 'Rhea Kapoor',
    'age': 29,
    'gender': 'woman',
    'city': 'in-mh-mumbai',
    'photoUrls': [
      'https://example.com/$uid-1.jpg',
      'https://example.com/$uid-2.jpg',
      'https://example.com/$uid-3.jpg',
    ],
    'promptAnswers': [
      {'prompt': 'A perfect event', 'answer': 'A sunset walk'},
      {'prompt': 'Typical Sunday', 'answer': 'Coffee and a long read'},
      {'prompt': 'Together we could', 'answer': 'Try every new place'},
    ],
    'relationshipGoal': 'relationship',
  },
  'event': {
    'eventId': eventId,
    'organizerId': 'organizer-1',
    'startTime': startTime.toUtc().toIso8601String(),
    'endTime': startTime
        .add(const Duration(hours: 1))
        .toUtc()
        .toIso8601String(),
    'meetingPoint': 'Carter Road',
    'activityKind': 'socialRun',
    'photoUrl': null,
    'viewerBookingStatus': 'canBookNow',
  },
  'reasonCodes': [
    'attending_event',
    'booking_available',
    'mutual_preferences',
    'showcase_ready',
  ],
  'suggestionToken': 'tttttttttttttttttttttttttttttttttttttttt.$uid',
  'tokenExpiresAt': startTime.toUtc().toIso8601String(),
});

void main() {
  test('callable context includes only booked or bookable events', () {
    final organizer = organizers.buildOrganizer(id: 'cross-paths-context-club');
    ExploreEventItem item(String id, ViewerEventAvailabilityStatus status) =>
        _item(
          id: id,
          organizer: organizer,
          startTime: DateTime(2026, 8, 8, 18),
          availability: ViewerEventAvailability(
            status: status,
            spotsRemaining: 4,
            isSaved: false,
            isHosted: false,
            isOrganizerMember: false,
          ),
        );

    expect(
      crossPathsExploreEventIds(
        ExploreFeedViewModel(
          items: [
            item('open', ViewerEventAvailabilityStatus.open),
            item('joined', ViewerEventAvailabilityStatus.joined),
            item('waitlist', ViewerEventAvailabilityStatus.waitlistAvailable),
            item('blocked', ViewerEventAvailabilityStatus.membershipRequired),
          ],
        ),
      ),
      ['open', 'joined'],
    );
    final unselected = item('unselected', ViewerEventAvailabilityStatus.open);
    expect(
      crossPathsExploreEventIds(
        ExploreFeedViewModel(
          items: [
            ExploreEventItem(
              event: unselected.event.copyWith(
                crossPathsDiscoveryEnabled: false,
              ),
              organizer: unselected.organizer,
              availability: unselected.availability,
            ),
          ],
        ),
      ),
      isEmpty,
    );
  });

  test(
    'Explore shows two people at most, one card each, for listed events',
    () {
      final organizer = organizers.buildOrganizer(id: 'cross-paths-event-club');
      final starts = [
        for (var index = 0; index < 4; index += 1)
          DateTime(2026, 7, 2, 9 + index),
      ];
      final items = [
        for (var index = 0; index < starts.length; index += 1)
          _item(
            id: 'cross-paths-event-$index',
            organizer: organizer,
            startTime: starts[index],
          ),
      ];

      final people = exploreCrossPathsEntries([
        // Not in the feed: skipped.
        _suggestion(
          uid: 'person-0',
          eventId: 'unlisted-event',
          startTime: starts[0],
        ),
        _suggestion(
          uid: 'person-1',
          eventId: 'cross-paths-event-0',
          startTime: starts[0],
        ),
        // The same person again: one card each.
        _suggestion(
          uid: 'person-1',
          eventId: 'cross-paths-event-1',
          startTime: starts[1],
        ),
        _suggestion(
          uid: 'person-2',
          eventId: 'cross-paths-event-3',
          startTime: starts[3],
        ),
        _suggestion(
          uid: 'person-3',
          eventId: 'cross-paths-event-2',
          startTime: starts[2],
        ),
      ], items);

      expect(people.map((person) => person.suggestion.profile.uid), [
        'person-1',
        'person-2',
      ]);
      expect(people.map((person) => person.item.event.id), [
        'cross-paths-event-0',
        'cross-paths-event-3',
      ]);
      expect(people.map((person) => person.position), [0, 1]);
    },
  );
}
