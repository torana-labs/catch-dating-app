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
    required this.onRetry,
  });

  final EventContestBoard board;
  final EventContest contest;
  final HostMatchesState state;

  /// Reads the marks again after they failed.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marks = state.marksOf(contest);
    final mark = state.markOf(contest);
    void pop(HostMatchesDecision decision) =>
        Navigator.of(context).pop(decision);
    return CatchSheet.standard(
      title: contestName(l10n, board, contest),
      subtitle: contestPart(l10n, board, contest),
      footer: contest.status == EventContestStatus.called
          ? CatchButton.sheet(
              role: CatchButtonEmphasis.commit,
              label: l10n.hostMatchesFinishTurn,
              onPressed: () => pop(const HostMatchesTurnEnded()),
            )
          : null,
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (board.isJudged && state.marksError != null)
            CatchSection.failed(
              message: l10n.loadFailedTheMarks,
              retryLabel: l10n.sharedActionTryAgain,
              // The board underneath reads them; this sheet showed them once.
              onRetry: () {
                Navigator.of(context).pop();
                onRetry();
              },
            )
          else if (board.isJudged && state.marksChecking)
            const CatchSection.loading(rows: 3)
          else if (board.isJudged)
            CatchSection(
              title: marks.isEmpty
                  ? null
                  : l10n.hostMatchesMarks(
                      count: marks.length,
                      mark: mark == null ? '' : contestScore([mark]),
                    ),
              whenEmpty: CatchEmptyReason.fillsItself(
                title: l10n.hostMatchesMarks(count: 0, mark: ''),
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
                  CatchIndexRow(
                    title: l10n.hostMatchesJudge(number: index + 1),
                    body: mark.note,
                    onTap: null,
                    end: CatchRowEnd.value(contestScore([mark.mark])),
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
      ),
    );
  }
}
