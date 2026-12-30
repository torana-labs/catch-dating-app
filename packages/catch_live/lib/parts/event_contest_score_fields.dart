import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/parts/event_contest_labels.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The two scores somebody types for one match, and what is wrong with them.
class EventContestScoreEntry extends ChangeNotifier {
  EventContestScoreEntry(List<int>? scores)
    : fields = [
        for (final index in [0, 1])
          TextEditingController(text: scores?[index].toString() ?? ''),
      ];

  final List<TextEditingController> fields;

  String? get problem => _problem;
  String? _problem;

  /// The scores, or null with a [problem] that says what to change.
  List<int>? read(
    AppLocalizations l10n,
    EventContestBoard board,
    EventContest contest,
  ) {
    final scores = [for (final field in fields) ?int.tryParse(field.text)];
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
    notifyListeners();
    return decided ? scores : null;
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }
}

/// One field a side, named after who plays on it.
class EventContestScoreFields extends StatelessWidget {
  const EventContestScoreFields({
    super.key,
    required this.board,
    required this.contest,
    required this.entry,
  });

  final EventContestBoard board;
  final EventContest contest;
  final EventContestScoreEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: entry,
      builder: (context, _) => CatchFieldLanes.divided(
        children: [
          for (final (index, side) in contest.sides.indexed)
            CatchField.input(
              key: ValueKey<String>('event-contest-score-$index'),
              copy: catchFieldCopy(l10n),
              title: l10n.contestSide(board, side),
              titleMaxLines: 3,
              contractExemption:
                  'One of the two scores; the callable checks the pair.',
              controller: entry.fields[index],
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              textInputAction: index == 0
                  ? TextInputAction.next
                  : TextInputAction.done,
              errorText: index == contest.sides.length - 1
                  ? entry.problem
                  : null,
            ),
        ],
      ),
    );
  }
}
