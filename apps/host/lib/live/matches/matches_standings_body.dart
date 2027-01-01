import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/matches/matches_body.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_pages/live_room/widgets/event_contest_places_section.dart';
import 'package:catch_pages/live_room/widgets/event_contest_pool_section.dart';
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
    return CatchDataBody<HostMatchesState>(
      data: switch (state.status) {
        _ when board != null => CatchData.ready(state),
        HostMatchesStatus.loading => const CatchData.loading(),
        HostMatchesStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostMatchesErrorTitle,
            message: l10n.hostLiveErrorBody,
            retryLabel: l10n.hostLiveRetry,
            onRetry: onRetry,
          ),
        ),
        _ => CatchData.empty(
          CatchEmptyState(
            title: l10n.hostMatchesStandings,
            message: state.plan?.progression?.kind == EventProgressionKind.turns
                ? l10n.hostMatchesStandingsTurnsNone
                : l10n.hostMatchesStandingsNone,
          ),
        ),
      },
      sample: HostMatchesState.sample,
      sectionsBuilder: (state) {
        final board = state.board!;
        final rounds = board.knockoutRounds;
        return [
          if (board.placings.isNotEmpty)
            EventContestPlacesSection(board: board)
          else if (board.isJudged)
            HostMatchesMarksSection(state: state, board: board),
          for (final (index, _) in board.pools.indexed)
            EventContestPoolSection(board: board, index: index),
          for (final (index, round) in rounds.indexed)
            HostMatchesRoundSection(
              title: contestRound(l10n, rounds.length - 1 - index),
              board: board,
              contests: round,
            ),
          if (board.thirdPlace case final contest?)
            HostMatchesRoundSection(
              title: l10n.eventMatchesThirdPlace,
              board: board,
              contests: [contest],
            ),
        ];
      },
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
  });

  final HostMatchesState state;
  final EventContestBoard board;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marked = [
      for (final contest in board.contests)
        if (state.markOf(contest) case final mark?) (contest, mark),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return CatchSection(
      title: l10n.hostMatchesStandings,
      empty: l10n.hostMatchesStandingsTurnsNone,
      footer: marked.isEmpty
          ? null
          : CatchText(
              l10n.hostMatchesMarksPrivate,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
      children: [
        if (marked.isNotEmpty)
          CatchTable(
            label: l10n.hostMatchesStandings,
            columns: [
              CatchTableColumn(label: l10n.hostMatchesTablePlace, flex: 2),
              CatchTableColumn(label: l10n.hostMatchesTableName, flex: 5),
              CatchTableColumn(
                label: l10n.hostMatchesTableMarks,
                flex: 2,
                variant: CatchTableColumnVariant.number,
              ),
              CatchTableColumn(
                label: l10n.hostMatchesTableAverage,
                flex: 3,
                variant: CatchTableColumnVariant.number,
              ),
            ],
            children: [
              for (final (contest, mark) in marked)
                CatchTableRow.cells(
                  cells: [
                    CatchTableCell.number(
                      1 + marked.where((other) => other.$2 > mark).length,
                    ),
                    CatchTableCell.text(contestName(l10n, board, contest)),
                    CatchTableCell.number(state.marksOf(contest).length),
                    CatchTableCell.number(mark, text: contestScore([mark])),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}

/// One knockout round: its matches with their scores, or when they are
/// planned.
class HostMatchesRoundSection extends StatelessWidget {
  const HostMatchesRoundSection({
    super.key,
    required this.title,
    required this.board,
    required this.contests,
  });

  final String title;
  final EventContestBoard board;
  final List<EventContest> contests;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: title,
      children: [
        CatchTimelineList(
          copy: matchesTimelineCopy(l10n),
          steps: [
            for (final contest in contests)
              CatchSectionStep(
                title: contestName(l10n, board, contest),
                subtitle: board.placeOf(contest),
                status: contest.status == EventContestStatus.called
                    ? CatchSectionStepStatus.current
                    : contest.status.isAhead
                    ? CatchSectionStepStatus.next
                    : CatchSectionStepStatus.done,
                meta: switch (contest.status) {
                  EventContestStatus.walkover => l10n.eventMatchesNoShow,
                  EventContestStatus.cancelled => l10n.hostMatchesCancelled,
                  EventContestStatus.called => l10n.eventMatchesOnNow,
                  _ when contest.scores != null => contestScore(
                    contest.scores!,
                  ),
                  _ when contest.startsAt != null => AppTimeFormatters.time(
                    contest.startsAt!,
                  ),
                  _ => null,
                },
              ),
          ],
        ),
      ],
    );
  }
}
