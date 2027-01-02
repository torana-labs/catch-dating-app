import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_flow_state.dart';

/// The date and time changes, shared by the create and edit controllers:
/// each edits the draft through [edit]. Nothing here saves.
mixin CreateScheduleFields {
  CreateFlowState get state;
  set state(CreateFlowState value);

  /// Applies [change] to the draft.
  void edit(EventDraft Function(EventDraft draft) change);

  void setDate(DateTime date) =>
      edit((draft) => draft.copyWith(eventLocalDate: createLocalDate(date)));

  void setStart(int hour, int minute) {
    final duration = createDurationFrom(
      state.draft,
      hour,
      minute,
      multiDay: state.multiDay,
    );
    edit(
      (draft) => draft.copyWith(
        eventLocalStartTime: createLocalTime(hour, minute),
        durationMinutes: duration,
      ),
    );
  }

  /// The end as minutes after the start, crossing midnight when earlier. It
  /// leaves the event over one day or more as it was: an end picked by mistake
  /// must not add a day to the one picked after it.
  void setEnd(int hour, int minute) {
    final multiDay = state.multiDay;
    _setDuration(
      createDurationTo(state.draft, hour, minute, multiDay: multiDay),
    );
    state = state.copyWith(multiDayChoice: multiDay);
  }

  /// Whether the event ends on a later date than it starts. Turned on, it
  /// first ends the day after; turned off, on its own night.
  void setMultiDay(bool on) {
    final duration = createDurationOver(state.draft, multiDay: on);
    if (duration == null || !state.canChange) return;
    _setDuration(duration);
    state = state.copyWith(multiDayChoice: on);
  }

  /// Another date to end on, at the same time; one it cannot end on is left.
  void setEndDate(DateTime date) =>
      _setDuration(createDurationToDate(state.draft, date));

  void _setDuration(int? minutes) {
    if (minutes == null) return;
    edit((draft) => draft.copyWith(durationMinutes: minutes));
  }
}
