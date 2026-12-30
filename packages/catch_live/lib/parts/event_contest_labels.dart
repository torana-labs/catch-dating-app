import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';

// The words one event's matches or stage turns go by, the same in the Host
// app, the guest app and, in `eventMatches.ts`, on the website.

/// Who a side is, or which match on court decides it.
String contestSide(
  AppLocalizations l10n,
  EventContestBoard board,
  EventContestSide side,
) {
  if (board.entry(side.entryId) case final entry?) return entry.name;
  final from = board.contest(side.fromContestId);
  final place = from?.status == EventContestStatus.called
      ? board.placeOf(from!)
      : null;
  if (place == null) return l10n.eventMatchesUndecided;
  return side.takesLoser
      ? l10n.eventMatchesLoserFrom(round: place)
      : l10n.eventMatchesWinnerFrom(round: place);
}

/// "Lob Goblins v Quiet Thunder", or whose turn it is.
String contestName(
  AppLocalizations l10n,
  EventContestBoard board,
  EventContest contest,
) => switch (contest.sides) {
  [final only] => contestSide(l10n, board, only),
  [final first, final second] => l10n.eventMatchesVersus(
    first: contestSide(l10n, board, first),
    second: contestSide(l10n, board, second),
  ),
  _ => l10n.eventMatchesUndecided,
};

/// "Pool A".
String contestPool(AppLocalizations l10n, int index) {
  final letter = String.fromCharCode('A'.codeUnitAt(0) + index % 26);
  return l10n.eventMatchesPool(
    letter: index < 26 ? letter : '$letter${index ~/ 26 + 1}',
  );
}

/// A knockout round's name, by how many rounds follow it. A bye in the
/// first round does not change its name.
String contestRound(AppLocalizations l10n, int roundsAfter) =>
    switch (roundsAfter) {
      0 => l10n.eventMatchesFinal,
      1 => l10n.eventMatchesSemifinals,
      2 => l10n.eventMatchesQuarterfinals,
      _ => l10n.eventMatchesRoundOf(sides: 2 << roundsAfter),
    };

/// Which part of the event one belongs to: "Pool A", "Semifinals" or
/// "Turn 3 of 5".
String contestPart(
  AppLocalizations l10n,
  EventContestBoard board,
  EventContest contest,
) {
  switch (contest.stage) {
    case EventContestStage.pool:
      return contestPool(l10n, contest.poolIndex ?? 0);
    case EventContestStage.knockout:
      if (contest.isForThirdPlace) return l10n.eventMatchesThirdPlace;
      final rounds = board.knockoutRounds;
      final index = rounds.indexWhere(
        (round) => round.any((other) => other.id == contest.id),
      );
      return contestRound(l10n, rounds.length - 1 - index);
    case EventContestStage.turn:
      return l10n.eventMatchesTurn(
        number: contest.order + 1,
        total: board.contests.length,
      );
  }
}

/// "3 min left" or "6 min over".
String contestClock(AppLocalizations l10n, int minutesLeft) => minutesLeft < 0
    ? l10n.eventMatchesMinutesOver(minutes: -minutesLeft)
    : l10n.eventMatchesMinutesLeft(minutes: minutesLeft);

/// "Started 10:20 AM", for a board that may be behind.
String contestStarted(AppLocalizations l10n, DateTime startsAt) =>
    l10n.eventMatchesStarted(time: AppTimeFormatters.time(startsAt));

/// "11–7", or a mark such as "8.5".
String contestScore(List<num> scores) =>
    scores.map(NumberFormat('0.##').format).join('–');

/// How the time left reads: late once it runs over.
CatchIndexRowTone contestClockTone(int minutesLeft) =>
    minutesLeft < 0 ? CatchIndexRowTone.warning : CatchIndexRowTone.neutral;
