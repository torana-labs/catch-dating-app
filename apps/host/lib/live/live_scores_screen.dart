import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_scores_body.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The live console's Scores view: entering and revealing a round. It holds
/// what the host entered for this round until it is saved, and runs the
/// existing record and reveal commands, and Stop the countdown cancels a
/// running reveal countdown; the scoreboard listener brings the result
/// back. The console's screen draws the frame around it.
class HostLiveScoresSection extends ConsumerStatefulWidget {
  const HostLiveScoresSection({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostLiveScoresSection> createState() =>
      _HostLiveScoresSectionState();
}

class _HostLiveScoresSectionState extends ConsumerState<HostLiveScoresSection> {
  var _entered = const <String, int>{};

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final state = ref.watch(hostLiveScoresControllerProvider(event));
    final revealed = state.revealRoundIndex;
    // A failure goes when its round does. Another host saving the round first is
    // the one that stays: what was typed here is not what was saved.
    final startMutation = EventSuccessController.startRevealCountdownMutation(
      revealed,
    );
    final revealMutation = EventSuccessController.revealRoundMutation(revealed);
    keepNewestMutationFailure(ref, [
      EventSuccessController.recordUnitOutcomesMutation,
      startMutation,
      revealMutation,
      EventSuccessController.cancelRevealCountdownMutation,
    ]);
    final save = ref.watch(EventSuccessController.recordUnitOutcomesMutation);
    final countdown = ref.watch(startMutation);
    final reveal = ref.watch(revealMutation);
    final stop = ref.watch(
      EventSuccessController.cancelRevealCountdownMutation,
    );
    return HostLiveScoresBody(
      state: state,
      entered: _entered,
      saving: save.isPending,
      revealing: countdown.isPending || reveal.isPending,
      stopping: stop.isPending,
      saveError: failedMutationError(save),
      revealError:
          failedMutationError(countdown) ?? failedMutationError(reveal),
      stopError: failedMutationError(stop),
      onEnter: (sideId, value) =>
          setState(() => _entered = state.enter(_entered, sideId, value)),
      onSave: () => unawaited(_save(state)),
      onReveal: () => unawaited(_reveal(state)),
      onStopCountdown: () => runHostLiveCommand(
        EventSuccessController.cancelRevealCountdownMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .cancelRevealCountdown(
                eventId: event.id,
                expectedRevision: state.liveControlRevision,
              ),
        ),
      ),
      onRetry: () => ref
          .read(hostLiveReadActionsProvider)
          .retry(event, error: state.error),
    );
  }

  Future<void> _save(HostLiveScoresState state) async {
    final saved = EventSuccessController.recordUnitOutcomesMutation.run(
      ref,
      (tx) => tx
          .get(eventSuccessControllerProvider.notifier)
          .recordUnitOutcomes(
            eventId: widget.event.id,
            expectedRevision: state.standingsRevision,
            roundIndex: state.roundIndex,
            entries: state.outcomes(_entered),
          ),
    );
    try {
      await saved;
    } on Object {
      // It is said over Save; the entries stay to retry.
      return;
    }
    if (mounted) setState(() => _entered = const {});
  }

  Future<void> _reveal(HostLiveScoresState state) async {
    final round = state.revealRoundIndex;
    if (round == null) return;
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostLiveScoresRevealConfirmTitle(round: round + 1),
      message: l10n.hostLiveScoresRevealConfirmBody,
      actions: [
        CatchDialogAction(label: l10n.hostLiveScoresRevealCancel, value: false),
        CatchDialogAction(
          label: l10n.hostLiveScoresReveal,
          value: true,
          isDefault: true,
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    final controller = eventSuccessControllerProvider.notifier;
    if (state.countdownSeconds > 0) {
      runHostLiveCommand(
        EventSuccessController.startRevealCountdownMutation(round).run(
          ref,
          (tx) => tx
              .get(controller)
              .startRevealCountdown(
                eventId: widget.event.id,
                roundIndex: round,
                expectedRevision: state.liveControlRevision,
                confirmed: true,
              ),
        ),
      );
    } else {
      runHostLiveCommand(
        EventSuccessController.revealRoundMutation(round).run(
          ref,
          (tx) => tx
              .get(controller)
              .revealRound(
                eventId: widget.event.id,
                roundIndex: round,
                expectedRevision: state.liveControlRevision,
                confirmed: true,
              ),
        ),
      );
    }
  }
}
