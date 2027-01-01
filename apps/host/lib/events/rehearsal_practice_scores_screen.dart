import 'dart:async';

import 'package:catch_host_app/events/rehearsal_practice_actions.dart';
import 'package:catch_host_app/events/rehearsal_practice_controller.dart';
import 'package:catch_host_app/live/live_scores_body.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_operation_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The practice console's Scores view: entering and revealing a practice
/// round. It holds the points typed for this round until they are saved,
/// and runs the rehearsal's own outcome and reveal operations; the
/// rehearsal read brings the result back. Real guests never see a practice
/// reveal. The practice screen draws the frame around it.
class HostRehearsalPracticeScoresSection extends ConsumerStatefulWidget {
  const HostRehearsalPracticeScoresSection({
    super.key,
    required this.organizerId,
    required this.sessionId,
  });

  final String organizerId;
  final String sessionId;

  @override
  ConsumerState<HostRehearsalPracticeScoresSection> createState() =>
      _HostRehearsalPracticeScoresSectionState();
}

class _HostRehearsalPracticeScoresSectionState
    extends ConsumerState<HostRehearsalPracticeScoresSection> {
  var _entered = const <String, int>{};

  @override
  Widget build(BuildContext context) {
    final practice = ref.watch(
      hostRehearsalPracticeControllerProvider(widget.sessionId),
    );
    final operation = ref.watch(
      eventRehearsalRuntimeOperationControllerProvider(widget.sessionId),
    );
    final actions = HostRehearsalPracticeActions(
      context: context,
      ref: ref,
      organizerId: widget.organizerId,
      sessionId: widget.sessionId,
    );
    final state = practice.scores;
    final submitting = operation.isSubmitting;
    final reveal = operation.kind == RehearsalRuntimeOperationKind.reveal;
    final stop = operation.decision == RehearsalRevealAction.cancelPending;
    return HostLiveScoresBody(
      state: state,
      entered: _entered,
      onEnter: (sideId, value) =>
          setState(() => _entered = state.enter(_entered, sideId, value)),
      onSave: () => unawaited(_save(actions, practice.scores)),
      onReveal: () => unawaited(_reveal(actions, practice.scores)),
      onStopCountdown: state.countingDown
          ? () => unawaited(_run(actions, RehearsalRevealAction.cancelPending))
          : null,
      onRetry: () => ref.invalidate(eventRehearsalProvider(widget.sessionId)),
      saving:
          submitting &&
          operation.kind == RehearsalRuntimeOperationKind.outcomes,
      revealing: submitting && reveal && !stop,
      stopping: submitting && stop,
      saveError: operation.kind == RehearsalRuntimeOperationKind.outcomes
          ? operation.error
          : null,
      // Once the countdown ran out there is no Stop to say it over.
      revealError: reveal && !(stop && state.countingDown)
          ? operation.error
          : null,
      stopError: stop ? operation.error : null,
    );
  }

  Future<void> _save(
    HostRehearsalPracticeActions actions,
    HostLiveScoresState state,
  ) async {
    final rehearsal = ref
        .read(hostRehearsalPracticeControllerProvider(widget.sessionId))
        .rehearsal;
    if (rehearsal == null) return;
    if (await _settled(
      actions,
      (operation) => operation.kind == RehearsalRuntimeOperationKind.outcomes,
    )) {
      return;
    }
    final saved = await actions.recordOutcomes(
      rehearsal,
      expectedRevision: state.standingsRevision,
      roundIndex: state.roundIndex,
      entries: state.outcomes(_entered),
    );
    // A failed save keeps the entries to retry.
    if (saved && mounted) setState(() => _entered = const {});
  }

  Future<void> _reveal(
    HostRehearsalPracticeActions actions,
    HostLiveScoresState state,
  ) async {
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
    await _run(
      actions,
      state.countdownSeconds > 0
          ? RehearsalRevealAction.startCountdown
          : RehearsalRevealAction.publish,
      round: round,
      countdownSeconds: state.countdownSeconds,
    );
  }

  /// Resends the change the server has not confirmed, if there is one. True
  /// when that settles the press: it was the same change, or it failed again.
  /// Any other press goes on once the earlier change went through.
  Future<bool> _settled(
    HostRehearsalPracticeActions actions,
    bool Function(RehearsalRuntimeOperationState operation) same,
  ) async {
    final operation = ref.read(
      eventRehearsalRuntimeOperationControllerProvider(widget.sessionId),
    );
    if (!operation.canRetry) return false;
    final sent = await actions.retryRuntime();
    return !sent || !mounted || same(operation);
  }

  /// Runs one reveal decision, or resends the one the server has not
  /// confirmed.
  Future<void> _run(
    HostRehearsalPracticeActions actions,
    RehearsalRevealAction decision, {
    int? round,
    int? countdownSeconds,
  }) async {
    if (await _settled(
      actions,
      (operation) => operation.decision == decision,
    )) {
      return;
    }
    final rehearsal = ref
        .read(hostRehearsalPracticeControllerProvider(widget.sessionId))
        .rehearsal;
    if (rehearsal == null) return;
    actions.changeReveal(
      rehearsal,
      decision,
      expectedRound: round,
      countdownSeconds: decision == RehearsalRevealAction.startCountdown
          ? countdownSeconds
          : null,
    );
  }
}
