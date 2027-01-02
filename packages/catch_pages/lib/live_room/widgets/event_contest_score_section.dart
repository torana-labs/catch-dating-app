import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The two scores somebody types for one match, and what is wrong with them.
class EventContestScoreEntry {
  EventContestScoreEntry(List<int>? scores) : scores = [scores?[0], scores?[1]];

  /// What the two fields hold; null while one is empty.
  final List<int?> scores;

  String? get problem => _problem;
  String? _problem;

  /// The scores, or null with a [problem] that says what to change. Whoever
  /// shows the fields rebuilds after it.
  List<int>? read(
    AppLocalizations l10n,
    EventContestBoard board,
    EventContest contest,
  ) {
    final scores = [...this.scores.nonNulls];
    // Only a pool match can end level.
    final decided =
        scores.length == 2 &&
        (scores.first != scores.last ||
            contest.stage == EventContestStage.pool && board.decides(scores));
    _problem = scores.length < 2
        ? l10n.eventMatchesBothScores
        : decided
        ? null
        : l10n.eventMatchesNeedsWinner;
    return decided ? scores : null;
  }
}

/// One field a side, named after who plays on it.
class EventContestScoreSection extends StatefulWidget {
  const EventContestScoreSection({
    super.key,
    required this.board,
    required this.contest,
    required this.entry,
  });

  final EventContestBoard board;
  final EventContest contest;
  final EventContestScoreEntry entry;

  @override
  State<EventContestScoreSection> createState() =>
      _EventContestScoreSectionState();
}

class _EventContestScoreSectionState extends State<EventContestScoreSection> {
  @override
  Widget build(BuildContext context) {
    final EventContestScoreSection(:board, :contest, :entry) = widget;
    return CatchFormScope(
      limits: _limits,
      child: CatchSection(
        children: [
          for (final (index, side) in contest.sides.indexed)
            CatchNumberField(
              // No contract: fewer digits than the server takes; no game counts more.
              key: ValueKey<String>('event-contest-score-$index'),
              field: _ScoreField.points,
              label: contestSide(context.l10n, board, side),
              value: entry.scores[index],
              error: index == contest.sides.length - 1 ? entry.problem : null,
              onChanged: (score) =>
                  setState(() => entry.scores[index] = score?.toInt()),
            ),
        ],
      ),
    );
  }
}

enum _ScoreField { points }

/// Three digits are more than any game here counts.
const _limits = {_ScoreField.points: CatchFieldLimits(maxLength: 3)};
