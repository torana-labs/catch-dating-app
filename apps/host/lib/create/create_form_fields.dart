import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_flow_state.dart';

/// The create flow's date, place and plan changes: each edits the draft
/// through [edit]. Nothing here saves.
mixin CreateFormFields {
  CreateFlowState get state;

  /// Applies [change] to the draft.
  void edit(EventDraft Function(EventDraft draft) change);

  void setDate(DateTime date) =>
      edit((draft) => draft.copyWith(eventLocalDate: createLocalDate(date)));

  void setStart(int hour, int minute) => edit(
    (draft) =>
        draft.copyWith(eventLocalStartTime: createLocalTime(hour, minute)),
  );

  /// The end as minutes after the start, crossing midnight when earlier.
  void setEnd(int hour, int minute) {
    final duration = createDurationTo(state.draft, hour, minute);
    if (duration == null) return;
    edit((draft) => draft.copyWith(durationMinutes: duration));
  }

  /// Another day to end on, at the same time.
  void setEndDate(DateTime date) {
    final duration = createDurationToDate(state.draft, date);
    if (duration == null) return;
    edit((draft) => draft.copyWith(durationMinutes: duration));
  }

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
