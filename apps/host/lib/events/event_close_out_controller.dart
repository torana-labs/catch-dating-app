import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_live/data/event_attendance_report_repository.dart';
import 'package:catch_live/data/event_close_out_repository.dart';
import 'package:catch_live/domain/event_close_out.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_close_out_controller.g.dart';

/// Close-out, composed from the event, its attendee listeners, the
/// attendance report listener and the close-out listener: who came, who was
/// booked, who nobody checked in, who is recorded as not coming and the
/// after-closing choices already saved.
@riverpod
HostEventCloseOutState hostEventCloseOutController(
  Ref ref,
  HostEventRequest request,
) {
  final eventValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventProvider(request.eventId)),
  );
  final attendeesValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(request.eventId)),
  );
  final error = eventValue.error ?? attendeesValue.error;
  final attendees = attendeesValue.value;
  if (error != null && (attendees == null || !eventValue.hasData)) {
    return HostEventCloseOutState(
      status: HostEventCloseOutStatus.error,
      error: error,
    );
  }
  if (attendees == null || !eventValue.hasData) {
    return const HostEventCloseOutState.loading();
  }
  int byName(EventAttendee a, EventAttendee b) =>
      a.searchName.compareTo(b.searchName);
  final checked =
      attendees
          .where((attendee) => attendee.status == EventAttendeeStatus.checkedIn)
          .toList()
        ..sort(byName);
  final unchecked =
      attendees
          .where(
            (attendee) => attendee.status == EventAttendeeStatus.registered,
          )
          .toList()
        ..sort(byName);
  final closeOut = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventCloseOutProvider(request.eventId)),
  );
  // A report not written yet records nobody as not coming.
  final report = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendanceReportProvider(request.eventId)),
  );
  return HostEventCloseOutState(
    status: HostEventCloseOutStatus.ready,
    eventTitle: eventValue.value?.title,
    organizerId: request.organizerId,
    closeOut: closeOut.value ?? EventCloseOut.none,
    closeOutRead: closeOut.whenData((_) {}),
    report: report.value,
    reportLoading: !report.hasData && !report.hasError,
    reportError: report.hasData ? null : report.error,
    came: checked.length,
    booked: checked.length + unchecked.length,
    unchecked: List<EventAttendee>.unmodifiable(unchecked),
    checked: List<EventAttendee>.unmodifiable(checked),
  );
}
