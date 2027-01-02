import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_adapter.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rehearsal_controller.g.dart';

/// The rehearsal screen, composed from the rehearsal session read: its
/// event's name, its made-up guests and the plan's steps up to the one
/// being practised. The rehearsal's own state machine moves the steps.
@riverpod
HostRehearsalState hostRehearsalController(Ref ref, String sessionId) {
  final value = catchAsyncStateFromAsyncValue(
    ref.watch(eventRehearsalProvider(sessionId)),
  );
  final rehearsal = value.value;
  if (rehearsal == null) {
    return switch (value) {
      // It was removed, or never was: nothing broke.
      CatchAsyncState(error: DocumentNotFoundException()) =>
        const HostRehearsalState(status: HostRehearsalStatus.missing),
      CatchAsyncState(:final error?) => HostRehearsalState(
        status: HostRehearsalStatus.error,
        error: error,
      ),
      _ => const HostRehearsalState.loading(),
    };
  }
  final session = rehearsal.session;
  final ended =
      session.status == EventRehearsalStatus.complete ||
      session.status == EventRehearsalStatus.expired;
  final projection = buildEventRehearsalRuntimeProjection(
    rehearsal,
    practiceGuestLabel: '',
    latePracticeGuestLabel: '',
  );
  final runOfShow = EventSuccessRuntime(
    plan: projection.plan,
    event: projection.event,
    now: projection.event.startTime,
  ).runOfShowSteps;
  final started =
      session.status != EventRehearsalStatus.draft &&
      session.status != EventRehearsalStatus.ready;
  return HostRehearsalState(
    status: ended ? HostRehearsalStatus.ended : HostRehearsalStatus.running,
    title: session.setup.title,
    guests: session.actorCount,
    steps: List<HostRehearsalStep>.unmodifiable([
      for (final (index, step) in runOfShow.indexed)
        HostRehearsalStep(
          step: step,
          status: ended || (started && index < session.activeStepIndex)
              ? CatchSectionStepStatus.done
              : index == (started ? session.activeStepIndex : 0)
              ? CatchSectionStepStatus.current
              : CatchSectionStepStatus.next,
        ),
    ]),
  );
}
