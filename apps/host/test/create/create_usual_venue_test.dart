import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/create/create_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _hash = 'a' * 64;

const _venue = OrganizerEventVenue(
  organizerId: 'club-1',
  venueId: 'venue-1',
  label: 'Usual court',
  meetingLocation: EventMeetingLocation(
    name: 'Marina Courts',
    address: '1 Marina Road',
    latitude: 19.07,
    longitude: 72.87,
  ),
  status: OrganizerEventVenueStatus.active,
);

/// The place a create flow holds once the organizer's defaults arrived.
Future<EventDraft> _draftAfterDefaults({
  List<OrganizerEventVenue>? venues,
  Object? venuesError,
  EventDraft? resumed,
  void Function(CreateController controller)? beforeDefaults,
}) async {
  final args = CreateFlowArgs(
    organizer: buildOrganizer(
      locationCityId: 'in-mh-mumbai',
      locationMarketId: 'in-mh-mumbai',
    ),
    userId: 'host-1',
    now: DateTime(2026, 11),
    initialDraft: resumed,
  );
  final container = ProviderContainer(
    overrides: [
      managerEventSetupDefaultsViewProvider('club-1').overrideWith(
        (ref) => Stream.value(
          managerDefaultsViewOf(
            ManagerEventSetupDefaults(
              organizerId: 'club-1',
              cityId: 'in-mh-mumbai',
              marketId: 'in-mh-mumbai',
              timezone: 'Asia/Kolkata',
              organizerDefaultsRevision: 1,
              basicsReviewedHash: _hash,
              preferencesRevision: 1,
              preferences: const ManagerEventSetupPreferences(
                preferredVenueId: 'venue-1',
              ),
              preferencesHash: _hash,
              reviewedDefaultsHash: _hash,
            ),
          ),
        ),
      ),
      watchOrganizerEventVenuesProvider('club-1').overrideWith(
        (ref) => venuesError == null
            ? Stream.value(venues ?? [_venue])
            : Stream.error(venuesError),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(createControllerProvider(args), (_, _) {});
  beforeDefaults?.call(container.read(createControllerProvider(args).notifier));
  await pumpEventQueue();
  return container.read(createControllerProvider(args)).draft;
}

void main() {
  test("a new event starts at the organizer's usual venue", () async {
    final draft = await _draftAfterDefaults();
    expect(draft.meetingPoint, 'Marina Courts');
    expect(draft.meetingLocationAddress, '1 Marina Road');
    expect(draft.startingPointLat, 19.07);
  });

  test('a place the host already chose stays', () async {
    final draft = await _draftAfterDefaults(
      beforeDefaults: (controller) => controller.setPlace(
        const EventMeetingLocation(
          name: 'Harbor Hall',
          latitude: 19.1,
          longitude: 72.9,
        ),
      ),
    );
    expect(draft.meetingPoint, 'Harbor Hall');
    expect(draft.meetingLocationAddress, isNull);
  });

  test('a venue removed from the saved places is not suggested', () async {
    expect((await _draftAfterDefaults(venues: [])).meetingPoint, isNull);
  });

  test('a draft picked up again keeps its place empty', () async {
    final draft = await _draftAfterDefaults(
      resumed: EventDraft(
        id: 'draft-1',
        organizerId: 'club-1',
        savedAt: DateTime(2026, 11),
      ),
    );
    expect(draft.meetingPoint, isNull);
  });

  test("places that can't be read leave the event without one", () async {
    final draft = await _draftAfterDefaults(venuesError: StateError('offline'));
    expect(draft.meetingPoint, isNull);
  });
}
