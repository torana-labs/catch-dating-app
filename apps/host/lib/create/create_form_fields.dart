import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_host_app/create/create_draft_values.dart';

/// The create flow's place and plan changes: each edits the draft
/// through [edit]. Nothing here saves.
mixin CreateFormFields {
  /// Applies [change] to the draft.
  void edit(EventDraft Function(EventDraft draft) change);

  void setPlace(EventMeetingLocation place) => edit(
    (draft) => draft.copyWith(
      meetingPoint: place.name,
      meetingLocationAddress: place.address,
      meetingLocationPlaceId: place.placeId,
      startingPointLat: place.latitude,
      startingPointLng: place.longitude,
    ),
  );

  void useTemplate(List<EventItineraryItem> steps) =>
      edit((draft) => draft.copyWith(itinerary: steps));

  void putStep(EventItineraryItem step) => edit((draft) {
    final steps = [...draft.itinerary];
    final index = steps.indexWhere((item) => item.id == step.id);
    if (index == -1) {
      steps.add(step);
    } else {
      steps[index] = step;
    }
    return draft.copyWith(itinerary: createSequenced(steps));
  });

  void removeStep(String id) => edit(
    (draft) => draft.copyWith(
      itinerary: createSequenced(
        draft.itinerary.where((item) => item.id != id).toList(),
      ),
    ),
  );
}
