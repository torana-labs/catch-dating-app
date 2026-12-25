import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'saved_venue_controller.g.dart';

/// Keeps the places an organizer uses again: saves the place of an event, so
/// the next event can start from it, and takes one off the list.
@riverpod
class SavedVenueController extends _$SavedVenueController {
  static final saveMutation = Mutation<OrganizerEventVenue>();
  static final archiveMutation = Mutation<OrganizerEventVenue>();

  /// The longest label the server takes; a place's own name can be longer.
  static const _maxLabelLength = 120;

  @override
  void build() {}

  /// A new venue named after the place.
  Future<OrganizerEventVenue> save({
    required String organizerId,
    required EventMeetingLocation meetingLocation,
  }) async {
    requireSignedInUid(ref, action: 'save a reusable event venue');
    final name = meetingLocation.name.trim();
    return ref
        .read(organizerEventVenueRepositoryProvider)
        .upsert(
          organizerId: organizerId,
          label: name.length > _maxLabelLength
              ? name.substring(0, _maxLabelLength).trimRight()
              : name,
          meetingLocation: meetingLocation.toJson(),
        );
  }

  /// Takes [venue] off the list. The server keeps it, archived, with
  /// everything else as it was.
  Future<OrganizerEventVenue> archive(OrganizerEventVenue venue) async {
    requireSignedInUid(ref, action: 'remove a reusable event venue');
    return ref
        .read(organizerEventVenueRepositoryProvider)
        .upsert(
          organizerId: venue.organizerId,
          venueId: venue.venueId,
          label: venue.label,
          meetingLocation: venue.meetingLocation.toJson(),
          defaultEventCapacity: venue.defaultEventCapacity,
          status: OrganizerEventVenueStatus.archived,
        );
  }
}
