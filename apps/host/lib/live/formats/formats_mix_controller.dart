import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_preference.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'formats_mix_controller.g.dart';

/// Team mixing, composed from listeners only: the plan (the step, the
/// reveal and its fence, the first-hello switch), the new tables and the
/// guest list for names.
@riverpod
HostFormatsMixState hostFormatsMixController(Ref ref, Event event) {
  // The board waits for the plan, the teams and who opted out of pods, and
  // any failure fails it: without the opt-outs a guest who asked to stay out
  // would be mixed in. Names are a detail until the guest list answers, but
  // a guest list that failed fails the board too.
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  final assignmentsRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessAssignmentsProvider(event.id)),
  );
  final attendeesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  );
  final preferencesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPreferencesProvider(event.id)),
  );
  for (final read in <CatchAsyncState<Object?>>[
    planRead,
    assignmentsRead,
    preferencesRead,
    attendeesRead,
  ]) {
    if (read.hasError) {
      return HostFormatsMixState(
        status: HostFormatsMixStatus.error,
        error: read.error,
      );
    }
  }
  if (planRead.isLoading ||
      assignmentsRead.isLoading ||
      preferencesRead.isLoading) {
    return const HostFormatsMixState.loading();
  }
  final plan = planRead.value;
  if (plan == null) {
    return const HostFormatsMixState(status: HostFormatsMixStatus.noPlan);
  }
  return hostFormatsMixState(
    event: event,
    plan: plan,
    assignments: assignmentsRead.value ?? const [],
    attendees: attendeesRead.value ?? const [],
    preferences: preferencesRead.value ?? const <EventSuccessPreference>[],
  );
}

/// Team mixing from the plan, the new tables and the guest list.
HostFormatsMixState hostFormatsMixState({
  required Event event,
  required EventSuccessPlan plan,
  required List<EventSuccessAssignment> assignments,
  required List<EventAttendee> attendees,
  List<EventSuccessPreference> preferences = const [],
}) {
  final optedOut = {
    for (final preference in preferences)
      if (preference.microPodsOptedOut) preference.uid,
  };
  final names = hostFormatsNames(attendees);
  final runtime = EventSuccessRuntime(
    plan: plan,
    event: event,
    now: event.startTime,
  );
  final steps = runtime.runOfShowSteps;
  final active = steps.isEmpty
      ? 0
      : plan.activeStepIndex.clamp(0, steps.length - 1);
  var startsAt = event.startTime;
  for (final step in steps.take(active)) {
    startsAt = startsAt.add(Duration(minutes: step.durationMinutes));
  }
  final byTable = <String, List<String>>{};
  for (final assignment in assignments) {
    final label = (assignment.unitLabel ?? assignment.label).trim();
    if (label.isEmpty) continue;
    byTable
        .putIfAbsent(label, () => <String>[])
        .add(names[assignment.uid] ?? assignment.displayTitle);
  }
  final labels = byTable.keys.toList()..sort();
  var rounds = 1;
  for (final assignment in assignments) {
    if (assignment.groupRotationSlots.length > rounds) {
      rounds = assignment.groupRotationSlots.length;
    }
  }
  final next = plan.publishedRevealRoundIndex + 1;
  return HostFormatsMixState(
    status: HostFormatsMixStatus.running,
    plan: plan,
    stepIndex: active,
    steps: steps.length,
    stepStartsAt: startsAt,
    tables: List.unmodifiable([
      for (final label in labels)
        HostFormatsTable(
          label: label,
          people: List.unmodifiable(byTable[label]!..sort()),
        ),
    ]),
    revealRoundIndex: next,
    countingDown: plan.revealStatus == EventSuccessRevealStatus.countingDown,
    revealed: next >= rounds,
    countdownSeconds: plan.structureConfig.revealCountdownSeconds,
    openers: plan.contextualOpenersEnabled,
    editable: List.unmodifiable(
      assignments.where((assignment) => !optedOut.contains(assignment.uid)),
    ),
    compatibility: runtime.compatibilityQuestionnaireEnabled,
  );
}
