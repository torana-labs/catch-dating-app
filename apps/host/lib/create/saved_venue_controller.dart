import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'saved_venue_controller.g.dart';

/// Saves the place of an event as one of the organizer's venues, so the next
/// event can start from it.
///
/// @feature saved-venues
@riverpod
class SavedVenueController extends _$SavedVenueController {
  static final saveMutation = Mutation<OrganizerEventVenue>();

  @override
  void build() {}

  /// A new venue, or a change to [venueId]. The venue takes the place's name.
  Future<OrganizerEventVenue> save({
    required String organizerId,
    required EventMeetingLocation meetingLocation,
    String? venueId,
    int? defaultEventCapacity,
  }) async {
    requireSignedInUid(ref, action: 'save a reusable event venue');
    return ref
        .read(organizerEventVenueRepositoryProvider)
        .upsert(
          organizerId: organizerId,
          venueId: venueId,
          label: meetingLocation.name,
          meetingLocation: meetingLocation.toJson(),
          defaultEventCapacity: defaultEventCapacity,
        );
  }
}
