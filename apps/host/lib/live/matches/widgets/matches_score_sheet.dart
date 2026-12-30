import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_host_app/live/matches/widgets/matches_absent_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_pages/live_room/widgets/event_contest_score_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One match's score: entering it, settling what the sides sent, or
/// correcting it. Marking a no-show and putting it back in the schedule are
/// here too. It pops a [HostMatchesDecision].
class HostMatchesScoreSheet extends StatefulWidget {
  const HostMatchesScoreSheet({
    super.key,
    required this.board,
    required this.contest,
    this.send,
  });

  final EventContestBoard board;
  final EventContest contest;

  /// A score for this match that has not reached the server.
  final EventContestUnsent? send;

  @override
  State<HostMatchesScoreSheet> createState() => _HostMatchesScoreSheetState();
}

class _HostMatchesScoreSheetState extends State<HostMatchesScoreSheet> {
  late final List<int>? _entered =
      widget.send?.scores ??
      widget.contest.scores?.map((score) => score.toInt()).toList() ??
      widget.contest.reports.firstOrNull?.scores;
  late final _entry = EventContestScoreEntry(_entered);

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final board = widget.board;
    final contest = widget.contest;
    final reports = contest.reports;
    final send = widget.send;
    final under = [
      ?board.placeOf(contest),
      contestPart(l10n, board, contest),
    ].join(' · ');
    return CatchSheet.standard(
      title: _entered == null
          ? l10n.hostMatchesScoreEnter
          : l10n.hostMatchesScoreTitle,
      subtitle: under,
      footer: CatchButton.sheet(
        role: CatchButtonEmphasis.commit,
        label: l10n.hostMatchesScoreConfirm,
        onPressed: _confirm,
      ),
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          if (CatchFilled.of(reports) case final reports?)
            CatchSection(
              children: [
                for (final report in reports)
                  CatchIndexRow(
                    title: l10n.hostMatchesSentBy(
                      score: contestScore(report.scores),
                      name: board.entry(report.entryId)?.name ?? '',
                    ),
                    titleMaxLines: 3,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
          EventContestScoreSection(
            board: board,
            contest: contest,
            entry: _entry,
          ),
          HostMatchesAbsentSection(board: board, contest: contest),
          if (send != null && send.refused)
            CatchButton(
              label: l10n.hostMatchesScoreForget,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => _pop(HostMatchesForgot(send)),
            )
          else if (!contest.status.isAhead)
            CatchButton(
              key: const ValueKey<String>('host-matches-reopen'),
              label: l10n.hostMatchesScoreReopen,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => _pop(const HostMatchesReopened()),
            ),
        ],
      ),
    );
  }

  void _confirm() {
    final scores = _entry.read(context.l10n, widget.board, widget.contest);
    if (scores != null) return _pop(HostMatchesScored(scores));
    setState(() {});
  }

  void _pop(HostMatchesDecision decision) =>
      Navigator.of(context).pop(decision);
}
