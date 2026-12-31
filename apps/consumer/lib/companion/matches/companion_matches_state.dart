import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:flutter/foundation.dart';

/// The one thing a guest needs to know first about their matches or turn.
sealed class CompanionMatchesHero {
  const CompanionMatchesHero();
}

final class CompanionMatchesOnNow extends CompanionMatchesHero {
  const CompanionMatchesOnNow(this.contest);
  final EventContest contest;
}

final class CompanionMatchesNext extends CompanionMatchesHero {
  const CompanionMatchesNext(this.contest);
  final EventContest contest;
}

/// Everything of theirs is over and their place is certain.
final class CompanionMatchesPlace extends CompanionMatchesHero {
  const CompanionMatchesPlace(this.placing);
  final EventContestPlacing placing;
}

final class CompanionMatchesTurnDone extends CompanionMatchesHero {
  const CompanionMatchesTurnDone(this.contest);
  final EventContest contest;
}

final class CompanionMatchesNothingNext extends CompanionMatchesHero {
  const CompanionMatchesNothingNext();
}

final class CompanionMatchesNotPlaying extends CompanionMatchesHero {
  const CompanionMatchesNotPlaying();
}

/// What a guest's score needs, most urgent first.
enum CompanionScoreStep {
  /// The server would not take the one saved here.
  refused,

  /// Still on this phone.
  unsent,

  /// The other side sent one; it is the guest's to confirm.
  confirm,
  disputed,

  /// Nobody has sent one.
  enter,

  /// The other side has yet to confirm the guest's.
  sent,
}

/// One of the guest's matches that needs a score, or a yes to one.
@immutable
class CompanionScoreTask {
  const CompanionScoreTask({
    required this.contest,
    required this.side,
    required this.step,
    this.own,
    this.theirs,
  });

  final EventContest contest;

  /// Which of the match's two sides is the guest's.
  final int side;
  final CompanionScoreStep step;
  final List<int>? own;
  final List<int>? theirs;
}

enum CompanionMatchesStatus { loading, error, notYet, ready }

/// A guest's matches or stage turn at one event, as plain values. Who they
/// play for is the server's word, never something on this phone.
@immutable
class CompanionMatchesState {
  const CompanionMatchesState({
    required this.status,
    required this.turns,
    this.board,
    this.playing = const [],
    this.sends = const [],
    this.error,
  });

  final CompanionMatchesStatus status;

  /// Turns on a stage, not matches on courts.
  final bool turns;
  final EventContestBoard? board;
  final List<EventEntryPlaying> playing;
  final List<EventContestUnsent> sends;
  final Object? error;

  Set<String> get mine => {for (final entry in playing) entry.entryId};

  /// The guest's own matches or turns, in the order of the draw.
  List<EventContest> get own {
    final mine = this.mine;
    return [
      for (final contest in board?.contests ?? const <EventContest>[])
        if (contest.sideEntryIds.any(mine.contains)) contest,
    ];
  }

  CompanionMatchesHero get hero {
    final board = this.board!;
    final mine = this.mine;
    bool isMine(EventContest contest) =>
        contest.sideEntryIds.any(mine.contains);
    if (board.onNow.where(isMine).firstOrNull case final now?) {
      return CompanionMatchesOnNow(now);
    }
    if (board.upNext.where(isMine).firstOrNull case final next?) {
      return CompanionMatchesNext(next);
    }
    if (!board.entries.any((entry) => mine.contains(entry.entryId))) {
      return const CompanionMatchesNotPlaying();
    }
    final own = this.own;
    final placing = board.finalPlaces
        .where((placing) => mine.contains(placing.entryId))
        .firstOrNull;
    if (placing != null && own.every((contest) => contest.status.isOver)) {
      return CompanionMatchesPlace(placing);
    }
    final turn = own
        .where(
          (contest) =>
              contest.stage == EventContestStage.turn &&
              contest.status == EventContestStatus.reported,
        )
        .firstOrNull;
    return turn == null
        ? const CompanionMatchesNothingNext()
        : CompanionMatchesTurnDone(turn);
  }

  List<CompanionScoreTask> tasks(DateTime now) {
    final board = this.board;
    if (board == null || board.result.kind != EventResultKind.match) {
      return const [];
    }
    return [for (final contest in own) ?_task(contest, now)]..sort((a, b) {
      final byStep = a.step.index.compareTo(b.step.index);
      return byStep != 0 ? byStep : a.contest.order.compareTo(b.contest.order);
    });
  }

  CompanionScoreTask? _task(EventContest contest, DateTime now) {
    final sides = contest.sideEntryIds;
    if (contest.sides.length != 2 ||
        sides.length != 2 ||
        contest.status.isOver) {
      return null;
    }
    final side = mine.contains(sides.first) ? 0 : 1;
    final own = contest.reportBy(sides[side]);
    final theirs = contest.reportBy(sides[1 - side]);
    final unsent = sends
        .where((send) => send.contestId == contest.id)
        .lastOrNull;
    CompanionScoreTask task(CompanionScoreStep step) => CompanionScoreTask(
      contest: contest,
      side: side,
      step: step,
      own: unsent?.scores ?? own,
      theirs: theirs,
    );
    if (unsent != null) {
      return task(
        unsent.refused ? CompanionScoreStep.refused : CompanionScoreStep.unsent,
      );
    }
    if (contest.status == EventContestStatus.disputed) {
      return task(CompanionScoreStep.disputed);
    }
    if (own != null) return task(CompanionScoreStep.sent);
    if (theirs != null) return task(CompanionScoreStep.confirm);
    // Players may start before the host sends them on, so the time is enough.
    final begun =
        contest.status == EventContestStatus.called ||
        contest.status == EventContestStatus.scheduled &&
            (contest.startsAt?.isAfter(now) == false);
    return begun ? task(CompanionScoreStep.enter) : null;
  }
}
