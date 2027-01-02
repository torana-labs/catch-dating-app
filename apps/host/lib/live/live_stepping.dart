import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/live_step_controller.dart';
import 'package:catch_host_app/live/live_step_dock.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The steps of an event under way, the same on the live console, the run and
/// the crawl: the dock that moves every guest's phone on, back, pauses and
/// finishes, and says which button works and why the last one failed.
mixin HostLiveStepping<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Event get steppingEvent;

  /// The step button pressed last.
  HostLiveStepPress _press = HostLiveStepPress.main;

  /// The dock of an event with a step to go on from. [onFinish] stands in for
  /// finishing it at once, where there is something to do first.
  CatchDock? stepDock({VoidCallback? onFinish}) {
    final state = ref.watch(hostLiveControllerProvider(steppingEvent));
    final mutations = [
      EventSuccessController.updateStepMutation,
      HostLiveStepCommands.pauseMutation,
      EventSuccessController.completePlanMutation,
    ];
    keepNewestMutationFailure(ref, mutations);
    final steps = [for (final mutation in mutations) ref.watch(mutation)];
    if (!HostLiveStepDock.shownFor(state)) return null;
    return HostLiveStepDock(
      context.l10n,
      state: state,
      working: steps.any((step) => step.isPending) ? _press : null,
      error: steps.map(failedMutationError).nonNulls.firstOrNull,
      onNext: () => _step(HostLiveStepPress.main, state, state.activeIndex + 1),
      onBack: () => _step(HostLiveStepPress.back, state, state.activeIndex - 1),
      onPause: () => _pause(HostLiveStepPress.pause, state, resume: false),
      onResume: () => _pause(HostLiveStepPress.main, state, resume: true),
      onFinish: onFinish ?? () => unawaited(finishEvent(state)),
    );
  }

  void _step(HostLiveStepPress press, HostLiveState state, int index) {
    if (index < 0 || index >= state.steps.length) return;
    setState(() => _press = press);
    EventSuccessController.updateStepMutation
        .run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .updateActiveStep(
                eventId: steppingEvent.id,
                activeStepIndex: index,
                expectedRevision: state.liveControlRevision,
                activeStepIsActivity: eventSuccessStepIsActivity(
                  state.steps[index].step,
                ),
              ),
        )
        .ignore();
  }

  void _pause(
    HostLiveStepPress press,
    HostLiveState state, {
    required bool resume,
  }) {
    setState(() => _press = press);
    HostLiveStepCommands.pauseMutation.run(ref, (tx) {
      final commands = tx.get(hostLiveStepCommandsProvider.notifier);
      return resume
          ? commands.resume(
              eventId: steppingEvent.id,
              expectedRevision: state.liveControlRevision,
            )
          : commands.pause(
              eventId: steppingEvent.id,
              expectedRevision: state.liveControlRevision,
            );
    }).ignore();
  }

  /// Finishes the event once the host says so: nothing takes it back.
  Future<void> finishEvent(HostLiveState state) async {
    final l10n = context.l10n;
    final sure = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostMatchesFinishTitle,
      message: state.contests
          ? l10n.hostMatchesFinishBody
          : l10n.hostLiveFinishBody,
      confirmLabel: l10n.hostMatchesFinishEvent,
    );
    if (!(sure ?? false) || !mounted) return;
    setState(() => _press = HostLiveStepPress.main);
    EventSuccessController.completePlanMutation
        .run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .completePlan(
                eventId: steppingEvent.id,
                expectedRevision: state.liveControlRevision,
                accountabilityAcknowledged: false,
              ),
        )
        .ignore();
  }
}
