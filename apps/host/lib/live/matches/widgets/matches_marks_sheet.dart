import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_host_app/live/matches/widgets/matches_absent_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A turn's marks, one row a judge. Judges give them, so the host can read
/// but never change one; it pops a [HostMatchesDecision].
class HostMatchesMarksSheet extends StatelessWidget {
  const HostMatchesMarksSheet({
    super.key,
    required this.board,
    required this.contest,
    required this.state,
  });

  final EventContestBoard board;
  final EventContest contest;
  final HostMatchesState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marks = state.marksOf(contest);
    final mark = state.markOf(contest);
    void pop(HostMatchesDecision decision) =>
        Navigator.of(context).pop(decision);
    return CatchSheet.sections(
      [
        if (board.isJudged)
          CatchSection(
            title: l10n.hostMatchesMarks(
              count: marks.length,
              mark: mark == null ? '' : contestScore([mark]),
            ),
            footer: board.revealed
                ? null
                : CatchText(
                    l10n.hostMatchesMarksPrivate,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              for (final (index, mark) in marks.indexed)
                CatchFactRow(
                  label: l10n.hostMatchesJudge(number: index + 1),
                  value: [
                    contestScore([mark.mark]),
                    ?mark.note,
                  ].join(' · '),
                ),
            ],
          ),
        if (!board.revealed) ...[
          HostMatchesAbsentSection(board: board, contest: contest),
          CatchButton(
            key: const ValueKey<String>('host-matches-reopen'),
            label: l10n.hostMatchesScoreReopen,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => pop(const HostMatchesReopened()),
          ),
        ],
      ],
      title: contestName(l10n, board, contest),
      subtitle: contestPart(l10n, board, contest),
      primary: contest.status == EventContestStatus.called
          ? CatchDockAction(
              label: l10n.hostMatchesFinishTurn,
              onPressed: () => pop(const HostMatchesTurnEnded()),
            )
          : null,
    );
  }
}
