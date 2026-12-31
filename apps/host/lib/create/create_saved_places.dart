import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';

/// Where keeping the picked place for next time stands.
enum CreatePlaceSave { offered, saving, saved }

/// The place [draft] has on the map, or null before one is picked.
EventMeetingLocation? createDraftPlace(EventDraft draft) {
  final name = (draft.meetingPoint ?? '').trim();
  final latitude = draft.startingPointLat;
  final longitude = draft.startingPointLng;
  if (name.isEmpty || latitude == null || longitude == null) return null;
  return EventMeetingLocation(
    name: name,
    address: draft.meetingLocationAddress,
    placeId: draft.meetingLocationPlaceId,
    latitude: latitude,
    longitude: longitude,
  );
}

/// Whether two places are the same spot, compared as the server compares an
/// event's place with the saved one it came from.
bool isSameCreatePlace(EventMeetingLocation a, EventMeetingLocation b) {
  String? id(EventMeetingLocation place) {
    final value = place.placeId?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  return (a.latitude - b.latitude).abs() < 1e-7 &&
      (a.longitude - b.longitude).abs() < 1e-7 &&
      id(a) == id(b);
}

/// What the step says about keeping [place]. Null offers nothing: no place
/// is picked, the saved places are not read yet, or it came from them.
CreatePlaceSave? createPlaceSave({
  required EventMeetingLocation? place,
  required List<OrganizerEventVenue>? venues,
  required bool saving,
  required OrganizerEventVenue? justSaved,
}) {
  if (place == null || venues == null) return null;
  if (saving) return CreatePlaceSave.saving;
  if (justSaved != null &&
      isSameCreatePlace(justSaved.meetingLocation, place)) {
    return CreatePlaceSave.saved;
  }
  final known = venues.any(
    (venue) => isSameCreatePlace(venue.meetingLocation, place),
  );
  return known ? null : CreatePlaceSave.offered;
}
