import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The place of the organizer's usual venue, which a new event suggests. Null
/// without one, once it is removed from the saved places, and when the saved
/// places can't be read.
Future<EventMeetingLocation?> readUsualPlace(
  Ref ref,
  String organizerId,
  ManagerEventSetupPreferences defaults,
) async {
  final venueId = defaults.preferredVenueId;
  if (venueId == null) return null;
  try {
    final venues = await ref.readFirstValue(
      watchOrganizerEventVenuesProvider(organizerId).future,
    );
    return usualVenue(venues, venueId)?.meetingLocation;
  } on Object {
    return null;
  }
}
