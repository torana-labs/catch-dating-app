import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/event_close_out_controller.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/live/formats/formats_sweep_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'formats_sweep_controller.g.dart';

/// The sweep, composed from listeners only: the guest list (who is checked
/// in and who is accounted for), the plan (its revision and whether it is
/// complete) and close-out (its switches).
@riverpod
HostFormatsSweepState hostFormatsSweepController(Ref ref, Event event) {
  // The guest list is the sweep, and the plan fences its moves and says
  // whether the night is over: either failing fails the board. Until the
  // plan answers, the sweep shows without its fence.
  final attendeesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  );
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  for (final read in <CatchAsyncState<Object?>>[attendeesRead, planRead]) {
    if (read.hasError) {
      return HostFormatsSweepState(
        status: HostFormatsSweepStatus.error,
        kind: hostFormatsSweepKind(event),
        error: read.error,
      );
    }
  }
  final attendees = attendeesRead.value;
  if (attendees == null) return const HostFormatsSweepState.loading();
  final plan = planRead.value;
  final closeOut = ref.watch(
    hostEventCloseOutControllerProvider(
      HostEventRequest(organizerId: event.organizerId, eventId: event.id),
    ),
  );
  return hostFormatsSweepState(
    event: event,
    attendees: attendees,
    plan: plan,
    closeOut: closeOut,
  );
}

/// The sweep from the guest list, the plan and close-out.
HostFormatsSweepState hostFormatsSweepState({
  required Event event,
  required List<EventAttendee> attendees,
  EventSuccessPlan? plan,
  HostEventCloseOutState? closeOut,
}) {
  final checkedIn = attendees.where((a) => a.isCheckedIn).toList();
  final out =
      checkedIn
          .where((a) => a.currentAccountabilityResolution == null)
          .map(
            (a) => HostFormatsOut(
              attendee: a,
              group: switch (a.arrivalGroup?.trim()) {
                final group? when group.isNotEmpty => group,
                _ => null,
              },
            ),
          )
          .toList()
        ..sort(
          (a, b) => a.attendee.searchName.compareTo(b.attendee.searchName),
        );
  return HostFormatsSweepState(
    status: HostFormatsSweepStatus.ready,
    kind: hostFormatsSweepKind(event),
    checkedIn: checkedIn.length,
    out: List<HostFormatsOut>.unmodifiable(out),
    liveControlRevision: plan?.liveControlRevision,
    finished: plan?.status == EventSuccessPlanStatus.complete,
    closeOut: closeOut?.status == HostEventCloseOutStatus.ready
        ? closeOut
        : null,
    closeOutChecking: closeOut?.status == HostEventCloseOutStatus.loading,
    closeOutError: closeOut?.status == HostEventCloseOutStatus.error
        ? closeOut?.error ?? StateError('Close-out could not be read.')
        : null,
  );
}

/// A crawl's guests go home; everyone else comes back to the start.
HostFormatsSweepKind hostFormatsSweepKind(Event event) =>
    event.eventFormat.interactionModel == EventInteractionModel.routeStops
    ? HostFormatsSweepKind.crawl
    : HostFormatsSweepKind.run;
