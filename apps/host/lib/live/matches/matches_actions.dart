import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/matches/matches_body.dart';
import 'package:catch_host_app/live/matches/matches_controller.dart';
import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_host_app/live/matches/matches_links_sheet.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_host_app/live/matches/widgets/matches_courts_sheet.dart';
import 'package:catch_host_app/live/matches/widgets/matches_marks_sheet.dart';
import 'package:catch_host_app/live/matches/widgets/matches_plan_sheet.dart';
import 'package:catch_host_app/live/matches/widgets/matches_score_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/actions/formats_plan_actions.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The one thing to do next, as the dock shows it.
typedef HostMatchesStep = ({
  /// What tells it from the step before and after.
  String id,
  CatchDockAction primary,
  CatchDockAction? secondary,
  String? caption,
});

/// Every change the board can ask for, with the spot it is asked for at. The
/// page watches them, and a new one takes down why an older one failed.
final List<(HostMatchesSpot, Mutation<dynamic>)> hostMatchesChanges = [
  for (final spot in HostMatchesSpot.values) ...[
    (spot, HostMatchesCommands.manageMutation(spot)),
    (spot, EventContestScores.sendMutation(spot)),
  ],
  (HostMatchesSpot.courts, HostFormatsCommands.saveCourtsMutation),
  (HostMatchesSpot.step, EventSuccessController.completePlanMutation),
];

/// What the board's changes are doing, from the [states] of
/// [hostMatchesChanges] in their order. [target] is what the last one is about.
///
/// A score on its way is not one of them: it waits on the device if it has to,
/// and the rest of the board goes on.
HostMatchesChange hostMatchesChangeOf(
  List<MutationState<dynamic>> states, {
  required String? target,
}) {
  ({HostMatchesSpot spot, String? target})? running;
  ({HostMatchesSpot spot, String? target, Object error})? failure;
  var leftOut = 0;
  for (final (index, (spot, change)) in hostMatchesChanges.indexed) {
    final state = states[index];
    if (state.isPending && change != EventContestScores.sendMutation(spot)) {
      running = (spot: spot, target: target);
    }
    if (failedMutationError(state) case final error?) {
      failure = (spot: spot, target: target, error: error);
    }
    // Changing the order of the turns draws again too.
    if (spot == HostMatchesSpot.upNext || spot == HostMatchesSpot.draw) {
      if (state case MutationSuccess(
        :final EventContestsSaved value,
      ) when value.leftOut > 0) {
        leftOut = value.leftOut;
      }
    }
  }
  return (running: running, failure: failure, leftOut: leftOut);
}

/// What the live board does: each change is one `manageEventContests` action,
/// and a score can wait on this device for a connection. Each is run for the
/// [HostMatchesSpot] it was asked for at, where [hostMatchesChangeOf] finds why
/// it did not go through.
class HostMatchesLiveActions {
  const HostMatchesLiveActions({
    required this.context,
    required this.ref,
    required this.event,
    required this.state,
    required this.now,
    required this.onTeams,
    required this.onTarget,
    required this.onStep,
  });

  final BuildContext context;
  final WidgetRef ref;
  final Event event;
  final HostMatchesState state;
  final DateTime now;

  /// Opens making the pairs or teams.
  final VoidCallback onTeams;

  /// Hears which match, turn or team a change is about, before it runs.
  final ValueChanged<String?> onTarget;

  /// Hears which step the dock was pressed for, before it runs.
  final ValueChanged<String> onStep;

  HostMatchesActions get board => HostMatchesActions(
    onRetry: () => ref.retryFailedReads(
      state.error,
      composition: hostMatchesControllerProvider(event),
    ),
    onCourts: () => unawaited(_courts()),
    onTeams: onTeams,
    onShare: () => context.pushNamed(
      Routes.hostEventShareScreen.name,
      pathParameters: {'organizerId': event.organizerId, 'eventId': event.id},
    ),
    onCheck: (contest) => unawaited(_check(contest)),
    onPlan: (contest) => unawaited(_plan(contest)),
    onNoShow: (entry) => unawaited(_noShow(HostMatchesSpot.missing, entry)),
    onRestore: (entry) => unawaited(
      _manage(
        HostMatchesSpot.missing,
        EventContestAction.restore,
        entryId: entry.entryId,
      ),
    ),
    onBringForward: () => unawaited(
      _manage(HostMatchesSpot.finish, EventContestAction.bringForward),
    ),
    onRedraw: () => unawaited(_redraw()),
    onLinks: () => unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => HostMatchesLinksSheet(
          eventId: event.id,
          judged: state.board?.isJudged ?? false,
        ),
      ),
    ),
  );

  /// The one thing to do next: plan, show, call, end the last turn, show the
  /// results, then finish the event. While a change runs, the one that was
  /// pressed says so and the other waits.
  HostMatchesStep? nextStep({
    required HostMatchesChange change,
    required VoidCallback onFinish,
  }) {
    final l10n = context.l10n;
    final board = state.board;
    final running = change.running?.spot;
    VoidCallback unlessBusy(VoidCallback action) => () {
      if (running == null) action();
    };
    HostMatchesStep one(
      String label,
      VoidCallback onPressed, {
      CatchDockAction? secondary,
      String? caption,
    }) => (
      id: '$label $caption',
      caption: caption,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-matches-dock'),
        label: label,
        loading:
            running == HostMatchesSpot.step ||
            (running == HostMatchesSpot.draw && board == null),
        onPressed: unlessBusy(() {
          onStep('$label $caption');
          onPressed();
        }),
      ),
      secondary: secondary,
    );
    if (board == null) {
      if (state.status != HostMatchesStatus.ready) return null;
      final matches = state.plan?.progression?.kind.hasMatches ?? false;
      return one(
        matches ? l10n.hostMatchesPlan : l10n.hostMatchesPlanTurns,
        () => unawaited(_draw()),
      );
    }
    if (!board.shown) {
      return one(
        l10n.hostMatchesShow,
        () => unawaited(_manage(HostMatchesSpot.step, EventContestAction.show)),
        secondary: CatchDockAction(
          label: l10n.hostMatchesShuffle,
          loading: running == HostMatchesSpot.draw,
          onPressed: unlessBusy(() => unawaited(_shuffle(board))),
        ),
      );
    }
    if (state.next case (:final contest, :final place)) {
      return one(
        board.hasTurns ? l10n.hostMatchesCallTurn : l10n.hostMatchesCallMatch,
        () => unawaited(
          _manage(
            HostMatchesSpot.step,
            EventContestAction.call,
            contest: contest,
            resourceUnitId: place.id,
          ),
        ),
        caption: l10n.hostMatchesCaption(
          match: contestName(l10n, board, contest),
          place: place.label,
        ),
      );
    }
    if (board.hasTurns) {
      if (board.onNow.firstOrNull case final last?) {
        return one(
          l10n.hostMatchesFinishTurn,
          () => unawaited(
            _manage(
              HostMatchesSpot.step,
              EventContestAction.finish,
              contest: last,
            ),
          ),
          caption: contestName(l10n, board, last),
        );
      }
    }
    if (state.canReveal) {
      return one(l10n.hostMatchesReveal, () => unawaited(_reveal()));
    }
    return state.allPlayed ? one(l10n.hostMatchesFinishEvent, onFinish) : null;
  }

  Future<void> _manage(
    HostMatchesSpot spot,
    EventContestAction action, {
    EventContest? contest,
    String? entryId,
    List<String>? entryIds,
    String? resourceUnitId,
    DateTime? startsAt,
    bool? withoutAllMarks,
    String? target,
  }) async {
    onTarget(target ?? entryId ?? contest?.id);
    try {
      await HostMatchesCommands.manageMutation(spot).run(
        ref,
        (tx) => tx
            .get(hostMatchesCommandsProvider.notifier)
            .manage(
              event.id,
              action,
              contest: contest,
              entryId: entryId,
              entryIds: entryIds,
              resourceUnitId: resourceUnitId,
              startsAt: startsAt,
              withoutAllMarks: withoutAllMarks,
            ),
      );
    } on Object {
      // The board says it at its spot.
    }
  }

  Future<void> _draw({List<String>? entryIds, DateTime? startsAt}) => _manage(
    HostMatchesSpot.draw,
    EventContestAction.draw,
    entryIds: entryIds,
    startsAt: startsAt,
  );

  Future<void> _shuffle(EventContestBoard board) => _draw(
    entryIds: [for (final entry in board.entries) entry.entryId]..shuffle(),
  );

  Future<void> _redraw() async {
    final l10n = context.l10n;
    if (await _sure(
      l10n.hostMatchesRedrawTitle,
      l10n.hostMatchesRedrawBody,
      l10n.hostMatchesRedraw,
    )) {
      await _draw();
    }
  }

  Future<void> _reveal() async {
    final l10n = context.l10n;
    final missing = state.withoutMarks;
    if (await _sure(
      l10n.hostMatchesRevealTitle,
      missing == 0
          ? l10n.hostMatchesRevealBody
          : l10n.hostMatchesRevealMissing(count: missing),
      l10n.hostMatchesReveal,
    )) {
      await _manage(
        HostMatchesSpot.step,
        EventContestAction.reveal,
        withoutAllMarks: missing > 0 ? true : null,
      );
    }
  }

  Future<void> _noShow(
    HostMatchesSpot spot,
    EventContestEntry entry, {
    EventContest? from,
  }) async {
    final l10n = context.l10n;
    if (await _sure(
      l10n.hostMatchesNoShowTitle(name: entry.name),
      state.board?.hasTurns ?? false
          ? l10n.hostMatchesNoShowTurnBody
          : l10n.hostMatchesNoShowBody,
      l10n.hostMatchesNoShowConfirm,
      cancel: l10n.hostMatchesNoShowKeep,
      danger: true,
    )) {
      await _manage(spot, EventContestAction.withdraw, entryId: entry.entryId);
    }
  }

  Future<void> _courts() async {
    final plan = state.plan;
    if (plan == null) return;
    final courts = await showCatchBottomSheet<int>(
      context: context,
      builder: (_) => const HostMatchesCourtsSheet(),
    );
    if (courts == null || !context.mounted) return;
    final capacity = plan.structureConfig.resourceCapacity;
    runHostLiveCommand(
      HostFormatsCommands.saveCourtsMutation.run(
        ref,
        (tx) => tx
            .get(hostFormatsCommandsProvider.notifier)
            .saveCourts(
              plan,
              plan.structureConfig.copyWith(
                resourceCapacity: EventSuccessResourceCapacity(
                  concurrentUnits: courts,
                  resourceLabelId:
                      capacity?.resourceLabelId ??
                      EventSuccessResourceLabelId.court,
                  seatsPerUnit: capacity?.seatsPerUnit,
                ),
              ),
            ),
      ),
    );
  }

  Future<void> _check(EventContest contest) async {
    final board = state.board;
    if (board == null) return;
    final send = state.sends
        .where((send) => send.contestId == contest.id)
        .lastOrNull;
    final decision = await showCatchBottomSheet<HostMatchesDecision>(
      context: context,
      builder: (_) => contest.stage == EventContestStage.turn
          ? HostMatchesMarksSheet(board: board, contest: contest, state: state)
          : HostMatchesScoreSheet(board: board, contest: contest, send: send),
    );
    if (decision != null && context.mounted) await _decide(contest, decision);
  }

  Future<void> _plan(EventContest contest) async {
    final board = state.board;
    if (board == null) return;
    final decision = await showCatchBottomSheet<HostMatchesDecision>(
      context: context,
      builder: (_) => HostMatchesPlanSheet(board: board, contest: contest),
    );
    if (decision != null && context.mounted) await _decide(contest, decision);
  }

  /// Where the board shows [contest], so what was decided about it is
  /// answered there.
  HostMatchesSpot _spotOf(EventContest contest) =>
      state.needs.any((need) => need.contest.id == contest.id)
      ? HostMatchesSpot.needs
      : contest.status == EventContestStatus.called
      ? HostMatchesSpot.places
      : contest.status.isAhead
      ? HostMatchesSpot.upNext
      : HostMatchesSpot.done;

  Future<void> _decide(EventContest contest, HostMatchesDecision decision) {
    final spot = _spotOf(contest);
    return switch (decision) {
      HostMatchesScored(:final scores) => _score(spot, contest, scores),
      HostMatchesNoShow(:final entry) => _noShow(spot, entry, from: contest),
      HostMatchesReopened() => _manage(
        spot,
        EventContestAction.reopen,
        contest: contest,
      ),
      HostMatchesForgot(:final send) =>
        ref.read(eventContestScoresProvider(event.id).notifier).dismiss(send),
      HostMatchesTurnEnded() => _manage(
        spot,
        EventContestAction.finish,
        contest: contest,
      ),
      HostMatchesCalled(:final resourceUnitId) => _manage(
        spot,
        EventContestAction.call,
        contest: contest,
        resourceUnitId: resourceUnitId,
      ),
      HostMatchesMoved(:final resourceUnitId, :final startsAt) => _manage(
        spot,
        EventContestAction.move,
        contest: contest,
        resourceUnitId: resourceUnitId,
        startsAt: startsAt,
      ),
      HostMatchesReordered(:final later) => _reorder(contest, later: later),
    };
  }

  Future<void> _reorder(EventContest contest, {required bool later}) async {
    final board = state.board;
    final entryId = contest.sideEntryIds.firstOrNull;
    if (board == null || entryId == null) return;
    // Everyone in the draw, in the order they take their turns.
    final order = [for (final entry in board.entries) entry.entryId];
    final from = order.indexOf(entryId);
    final to = from + (later ? 1 : -1);
    if (from < 0 || to < 0 || to >= order.length) return;
    order
      ..removeAt(from)
      ..insert(to, entryId);
    await _manage(
      HostMatchesSpot.upNext,
      EventContestAction.draw,
      entryIds: order,
      startsAt: board.startsAt,
    );
  }

  Future<void> _score(
    HostMatchesSpot spot,
    EventContest contest,
    List<int> scores,
  ) async {
    onTarget(contest.id);
    try {
      await EventContestScores.sendMutation(spot).run(
        ref,
        (tx) => tx
            .get(eventContestScoresProvider(event.id).notifier)
            .send(contest, scores, asHost: true),
      );
    } on Object catch (error) {
      // The board says it at its spot, for the score sent last. One that
      // another score went after says it here, with its match.
      final said = failedMutationError(
        ref.read(EventContestScores.sendMutation(spot)),
      );
      final board = state.board;
      if (!identical(said, error) && board != null && context.mounted) {
        showCatchNoticeError(
          context,
          error,
          title: contestName(context.l10n, board, contest),
          errorContext: AppErrorContext.event,
        );
      }
      return;
    }
    if (context.mounted && ref.read(isObviouslyOfflineProvider)) {
      showCatchNotice(context, context.l10n.hostMatchesScoreSaved);
    }
  }

  Future<bool> _sure(
    String title,
    String message,
    String confirm, {
    String? cancel,
    bool danger = false,
  }) async {
    final sure = await showCatchConfirmDialog(
      context: context,
      title: title,
      message: message,
      confirmLabel: confirm,
      cancelLabel: cancel,
      danger: danger,
    );
    return (sure ?? false) && context.mounted;
  }
}
