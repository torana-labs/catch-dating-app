import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';

/// The words one event's matches or stage turns go by, the same in the Host
/// app, the guest app and, in `eventMatches.ts`, on the website.
extension EventContestLabels on AppLocalizations {
  /// Who a side is, or which match on court decides it.
  String contestSide(EventContestBoard board, EventContestSide side) {
    if (board.entry(side.entryId) case final entry?) return entry.name;
    final from = board.contest(side.fromContestId);
    final place = from?.status == EventContestStatus.called
        ? board.placeOf(from!)
        : null;
    if (place == null) return eventMatchesUndecided;
    return side.takesLoser
        ? eventMatchesLoserFrom(round: place)
        : eventMatchesWinnerFrom(round: place);
  }

  /// "Lob Goblins v Quiet Thunder", or whose turn it is.
  String contestName(EventContestBoard board, EventContest contest) =>
      switch (contest.sides) {
        [final only] => contestSide(board, only),
        [final first, final second] => eventMatchesVersus(
          first: contestSide(board, first),
          second: contestSide(board, second),
        ),
        _ => eventMatchesUndecided,
      };

  /// "Pool A".
  String contestPool(int index) {
    final letter = String.fromCharCode('A'.codeUnitAt(0) + index % 26);
    return eventMatchesPool(
      letter: index < 26 ? letter : '$letter${index ~/ 26 + 1}',
    );
  }

  /// A knockout round's name, by how many rounds follow it. A bye in the
  /// first round does not change its name.
  String contestRound(int roundsAfter) => switch (roundsAfter) {
    0 => eventMatchesFinal,
    1 => eventMatchesSemifinals,
    2 => eventMatchesQuarterfinals,
    _ => eventMatchesRoundOf(sides: 2 << roundsAfter),
  };

  /// Which part of the event one belongs to: "Pool A", "Semifinals" or
  /// "Turn 3 of 5".
  String contestPart(EventContestBoard board, EventContest contest) {
    switch (contest.stage) {
      case EventContestStage.pool:
        return contestPool(contest.poolIndex ?? 0);
      case EventContestStage.knockout:
        if (contest.isForThirdPlace) return eventMatchesThirdPlace;
        final rounds = board.knockoutRounds;
        final index = rounds.indexWhere(
          (round) => round.any((other) => other.id == contest.id),
        );
        return contestRound(rounds.length - 1 - index);
      case EventContestStage.turn:
        return eventMatchesTurn(
          number: contest.order + 1,
          total: board.contests.length,
        );
    }
  }

  /// "3 min left" or "6 min over".
  String contestClock(int minutesLeft) => minutesLeft < 0
      ? eventMatchesMinutesOver(minutes: -minutesLeft)
      : eventMatchesMinutesLeft(minutes: minutesLeft);

  /// "Started 10:20 AM", for a board that may be behind.
  String contestStarted(DateTime startsAt) =>
      eventMatchesStarted(time: AppTimeFormatters.time(startsAt));
}

/// "11–7", or a mark such as "8.5".
String contestScore(List<num> scores) =>
    scores.map(NumberFormat('0.##').format).join('–');

/// How the time left reads: late once it runs over.
CatchIndexRowTone contestClockTone(int minutesLeft) =>
    minutesLeft < 0 ? CatchIndexRowTone.warning : CatchIndexRowTone.neutral;
