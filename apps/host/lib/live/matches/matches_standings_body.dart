import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_pages/live_room/widgets/event_contest_places_section.dart';
import 'package:catch_pages/live_room/widgets/event_contest_pool_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where everyone stands: the final places once they are known, each pool's
/// table and the knockout round by round, or the judges' marks for turns.
class HostMatchesStandingsBody extends StatelessWidget {
  const HostMatchesStandingsBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final HostMatchesState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = state.board;
    if (board == null) {
      return CatchPageBody.screen(
        child: switch (state.status) {
          HostMatchesStatus.loading => const CatchSkeleton.page(
            CatchSkeletonBlock.rows,
          ),
          HostMatchesStatus.error => CatchLocalizedErrorState(
            state.error ?? StateError('The matches could not be read.'),
            title: l10n.loadFailedTheStandings,
            context: AppErrorContext.event,
            onRetry: onRetry,
          ),
          _ => CatchEmptyState.because(
            CatchEmptyReason.fillsItself(
              title: l10n.emptyMatchesStandingsTitle,
              message:
                  state.plan?.progression?.kind == EventProgressionKind.turns
                  ? l10n.hostMatchesStandingsTurnsNone
                  : l10n.hostMatchesStandingsNone,
            ),
            icon: CatchIcons.people,
          ),
        },
      );
    }
    final rounds = board.knockoutRounds;
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (board.placings.isNotEmpty)
            EventContestPlacesSection(board: board)
          else if (board.isJudged)
            HostMatchesMarksSection(
              state: state,
              board: board,
              onRetry: onRetry,
            ),
          for (final (index, _) in board.pools.indexed)
            EventContestPoolSection(board: board, index: index),
          for (final (index, round) in rounds.indexed)
            if (CatchFilled.of(round) case final round?)
              CatchSection(
                title: contestRound(l10n, rounds.length - 1 - index),
                children: [
                  for (final contest in round)
                    HostMatchesMatchRow(board: board, contest: contest),
                ],
              ),
          if (board.thirdPlace case final contest?)
            CatchSection(
              title: l10n.eventMatchesThirdPlace,
              children: [HostMatchesMatchRow(board: board, contest: contest)],
            ),
        ],
      ),
    );
  }
}

/// The marks so far, the highest first. Only the host's team sees them before
/// the results are shown.
class HostMatchesMarksSection extends StatelessWidget {
  const HostMatchesMarksSection({
    super.key,
    required this.state,
    required this.board,
    required this.onRetry,
  });

  final HostMatchesState state;
  final EventContestBoard board;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.marksError != null) {
      return CatchSection.failed(
        title: l10n.hostMatchesStandings,
        message: l10n.loadFailedTheMarks,
        retryLabel: l10n.sharedActionTryAgain,
        onRetry: onRetry,
      );
    }
    if (state.marksChecking) {
      return CatchSection.loading(title: l10n.hostMatchesStandings, rows: 3);
    }
    final marked = [
      for (final contest in board.contests)
        if (state.markOf(contest) case final mark?) (contest, mark),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return CatchSection(
      title: l10n.hostMatchesStandings,
      whenEmpty: CatchEmptyReason.fillsItself(
        title: l10n.emptyMatchesMarksTitle,
      ),
      footer: marked.isEmpty
          ? null
          : CatchText(
              l10n.hostMatchesMarksPrivate,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
      children: [
        for (final (contest, mark) in marked)
          CatchIndexRow(
            title: contestName(l10n, board, contest),
            titleMaxLines: 3,
            body: l10n.hostMatchesMarks(
              count: state.marksOf(contest).length,
              mark: contestScore([mark]),
            ),
            rank: 1 + marked.where((other) => other.$2 > mark).length,
            density: CatchIndexRowSize.compact,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

/// One knockout match: its score, or when it is planned.
class HostMatchesMatchRow extends StatelessWidget {
  const HostMatchesMatchRow({
    super.key,
    required this.board,
    required this.contest,
  });

  final EventContestBoard board;
  final EventContest contest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchIndexRow(
      title: contestName(l10n, board, contest),
      titleMaxLines: 3,
      body: board.placeOf(contest),
      density: CatchIndexRowSize.compact,
      onTap: null,
      end: CatchRowEnd.value(switch (contest.status) {
        EventContestStatus.walkover => l10n.eventMatchesNoShow,
        EventContestStatus.cancelled => l10n.hostMatchesCancelled,
        EventContestStatus.called => l10n.eventMatchesOnNow,
        _ when contest.scores != null => contestScore(contest.scores!),
        _ when contest.startsAt != null => AppTimeFormatters.time(
          contest.startsAt!,
        ),
        _ => null,
      }),
    );
  }
}
