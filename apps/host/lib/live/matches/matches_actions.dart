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
import 'package:catch_live/actions/formats_plan_actions.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The one thing to do next, as the dock shows it.
typedef HostMatchesStep = ({
  CatchDockAction primary,
  CatchDockAction? secondary,
  String? caption,
});

/// What the live board does: each change is one `manageEventContests` action,
/// and a score can wait on this device for a connection. Whatever the server
/// refuses shows as a notice through its mutation.
class HostMatchesLiveActions {
  const HostMatchesLiveActions({
    required this.context,
    required this.ref,
    required this.event,
    required this.state,
    required this.now,
    required this.onTeams,
  });

  final BuildContext context;
  final WidgetRef ref;
  final Event event;
  final HostMatchesState state;
  final DateTime now;

  /// Opens making the pairs or teams.
  final VoidCallback onTeams;

  HostMatchesActions get board => HostMatchesActions(
    onRetry: () => ref.retryFailedReads(
      state.error ?? state.marksError,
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
    onNoShow: (entry) => unawaited(_noShow(entry)),
    onRestore: (entry) =>
        unawaited(_manage(EventContestAction.restore, entryId: entry.entryId)),
    onBringForward: () => unawaited(_manage(EventContestAction.bringForward)),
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
  /// results, then finish the event.
  HostMatchesStep? nextStep({
    required bool busy,
    required VoidCallback onFinish,
  }) {
    final l10n = context.l10n;
    final board = state.board;
    HostMatchesStep one(
      String label,
      VoidCallback? onPressed, {
      CatchDockAction? secondary,
      String? caption,
    }) => (
      caption: caption,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-matches-dock'),
        label: label,
        loading: busy,
        onPressed: busy ? null : onPressed,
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
        () => unawaited(_manage(EventContestAction.show)),
        secondary: CatchDockAction(
          label: l10n.hostMatchesShuffle,
          onPressed: busy ? null : () => unawaited(_shuffle(board)),
        ),
      );
    }
    if (state.next case (:final contest, :final place)) {
      return one(
        board.hasTurns ? l10n.hostMatchesCallTurn : l10n.hostMatchesCallMatch,
        () => unawaited(
          _manage(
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
          () => unawaited(_manage(EventContestAction.finish, contest: last)),
          caption: contestName(l10n, board, last),
        );
      }
    }
    if (state.canReveal) {
      return one(l10n.hostMatchesReveal, () => unawaited(_reveal()));
    }
    return state.allPlayed ? one(l10n.hostMatchesFinishEvent, onFinish) : null;
  }

  Future<EventContestsSaved?> _manage(
    EventContestAction action, {
    EventContest? contest,
    String? entryId,
    List<String>? entryIds,
    String? resourceUnitId,
    DateTime? startsAt,
    bool? withoutAllMarks,
  }) async {
    try {
      return await HostMatchesCommands.manageMutation.run(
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
      // The mutation's error shows as a notice.
      return null;
    }
  }

  Future<void> _draw({List<String>? entryIds, DateTime? startsAt}) async {
    final saved = await _manage(
      EventContestAction.draw,
      entryIds: entryIds,
      startsAt: startsAt,
    );
    if (saved == null || saved.leftOut == 0 || !context.mounted) return;
    showCatchNotice(
      context,
      context.l10n.hostMatchesLeftOut(count: saved.leftOut),
      tone: CatchNoticeTone.warning,
    );
  }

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
        EventContestAction.reveal,
        withoutAllMarks: missing > 0 ? true : null,
      );
    }
  }

  Future<void> _noShow(EventContestEntry entry) async {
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
      await _manage(EventContestAction.withdraw, entryId: entry.entryId);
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
          ? HostMatchesMarksSheet(
              board: board,
              contest: contest,
              state: state,
              onRetry: this.board.onRetry,
            )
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

  Future<void> _decide(EventContest contest, HostMatchesDecision decision) =>
      switch (decision) {
        HostMatchesScored(:final scores) => _score(contest, scores),
        HostMatchesNoShow(:final entry) => _noShow(entry),
        HostMatchesReopened() => _manage(
          EventContestAction.reopen,
          contest: contest,
        ),
        HostMatchesForgot(:final send) =>
          ref.read(eventContestScoresProvider(event.id).notifier).dismiss(send),
        HostMatchesTurnEnded() => _manage(
          EventContestAction.finish,
          contest: contest,
        ),
        HostMatchesCalled(:final resourceUnitId) => _manage(
          EventContestAction.call,
          contest: contest,
          resourceUnitId: resourceUnitId,
        ),
        HostMatchesMoved(:final resourceUnitId, :final startsAt) => _manage(
          EventContestAction.move,
          contest: contest,
          resourceUnitId: resourceUnitId,
          startsAt: startsAt,
        ),
        HostMatchesReordered(:final later) => _reorder(contest, later: later),
      };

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
    await _draw(entryIds: order, startsAt: board.startsAt);
  }

  Future<void> _score(EventContest contest, List<int> scores) async {
    try {
      await EventContestScores.sendMutation.run(
        ref,
        (tx) => tx
            .get(eventContestScoresProvider(event.id).notifier)
            .send(contest, scores, asHost: true),
      );
    } on Object {
      // The mutation's error shows as a notice.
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
      copy: catchDialogCopy(context.l10n),
      title: title,
      message: message,
      confirmLabel: confirm,
      cancelLabel: cancel,
      danger: danger,
    );
    return (sure ?? false) && context.mounted;
  }
}
