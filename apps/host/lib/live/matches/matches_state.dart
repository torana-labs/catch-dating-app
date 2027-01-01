import 'package:catch_formats/formats.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:flutter/foundation.dart';

/// Where the matches or stage turns are: still reading, unable to, missing
/// something the draw needs, ready to be drawn, or drawn.
enum HostMatchesStatus {
  loading,
  error,

  /// Nobody holds a place yet.
  nobody,

  /// The event has no courts, so no match could have a time.
  noCourts,

  /// Pairs or teams play, and guests have not been shown theirs.
  noTeams,

  /// Everything a draw needs is there.
  ready,
  board,
}

/// Where on the board the host asked for a change, so what it is doing and why
/// it failed show there.
enum HostMatchesSpot {
  /// The dock's next step.
  step,

  /// Drawing who plays when, for the first time or again.
  draw,
  courts,
  needs,
  places,
  upNext,
  missing,
  finish,
  done,
}

/// What the board's last change is doing: where it runs, or where and why it
/// did not go through.
///
/// Its `target` is the match, turn or team it is about, whose row answers.
typedef HostMatchesChange = ({
  ({HostMatchesSpot spot, String? target})? running,
  ({HostMatchesSpot spot, String? target, Object error})? failure,

  /// People the draw left out, as they are on no team.
  int leftOut,
});

/// Something about a match or turn only the host can settle.
@immutable
class HostMatchesNeed {
  const HostMatchesNeed(this.contest, {this.refused});

  final EventContest contest;

  /// A score entered offline that the server would not take.
  final EventContestUnsent? refused;
}

/// Someone due to play soon who is not all there.
@immutable
class HostMatchesMissing {
  const HostMatchesMissing({
    required this.entry,
    required this.contest,
    required this.here,
    required this.people,
  });

  final EventContestEntry entry;

  /// The one they are due in, or already called to.
  final EventContest contest;
  final int here;
  final int people;
}

/// A court or the stage, with what is on it and what comes next there.
typedef HostMatchesPlace = ({
  EventContestResource place,
  EventContest? on,
  EventContest? next,
});

/// Everything the Host's matches show, as plain values.
@immutable
class HostMatchesState {
  const HostMatchesState({
    required this.status,
    this.plan,
    this.board,
    this.marks = const {},
    this.sends = const [],
    this.people = const {},
    this.checkedIn = const {},
    this.error,
  });

  const HostMatchesState.loading() : this(status: HostMatchesStatus.loading);

  /// Two courts with a match each and two to come, whose shape the board loads
  /// in.
  static final sample = HostMatchesState(
    status: HostMatchesStatus.board,
    board: EventContestBoard(
      eventId: '',
      revision: 0,
      shown: true,
      progression: const EventProgression(kind: EventProgressionKind.knockout),
      result: const EventResultSettings(kind: EventResultKind.match),
      startsAt: DateTime(2026),
      endsAt: DateTime(2026),
      entries: const [
        EventContestEntry(entryId: 'a', name: 'Lantern Lane'),
        EventContestEntry(entryId: 'b', name: 'Harbour Lights'),
      ],
      resources: const [
        EventContestResource(id: '1', label: 'Court 1'),
        EventContestResource(id: '2', label: 'Court 2'),
      ],
      contests: [
        for (var index = 0; index < 4; index += 1)
          EventContest(
            id: '$index',
            stage: EventContestStage.knockout,
            sides: const [
              EventContestSide(entryId: 'a'),
              EventContestSide(entryId: 'b'),
            ],
            status: index < 2
                ? EventContestStatus.called
                : EventContestStatus.scheduled,
            resourceUnitId: '${index % 2 + 1}',
            startsAt: DateTime(2026),
          ),
      ],
    ),
  );

  final HostMatchesStatus status;
  final EventSuccessPlan? plan;
  final EventContestBoard? board;

  /// The judges' marks by who they are for.
  final Map<String, List<EventContestMark>> marks;

  /// Scores this device has not sent yet, or that were refused.
  final List<EventContestUnsent> sends;

  /// The guests behind each entry in the draw.
  final Map<String, List<String>> people;

  /// The guests who have checked in.
  final Set<String> checkedIn;
  final Object? error;

  /// Minutes before someone is due that the board says they are missing.
  static const dueSoonMinutes = 15;

  /// The score that waits on this device for a match.
  EventContestUnsent? waitingFor(EventContest contest) => sends
      .where((send) => send.contestId == contest.id && !send.refused)
      .lastOrNull;

  List<EventContestMark> marksOf(EventContest contest) =>
      marks[contest.sides.firstOrNull?.entryId] ?? const [];

  /// The average of a turn's marks, rounded as the server does; null before
  /// the first one.
  num? markOf(EventContest contest) {
    if (contest.scores?.firstOrNull case final shown?) return shown;
    final given = marksOf(contest);
    if (given.isEmpty) return null;
    final sum = given.fold<num>(0, (sum, mark) => sum + mark.mark);
    return (sum / given.length * 100).round() / 100;
  }

  /// What waits on the host, in the order it happened: a score nobody could
  /// send, one that only one side sent or both disagree on, and a turn that
  /// ended with no marks.
  List<HostMatchesNeed> get needs {
    final board = this.board;
    if (board == null) return const [];
    final refused = {
      for (final send in sends)
        if (send.refused) send.contestId: send,
    };
    return [
      for (final contest in board.contests)
        if (refused[contest.id] case final send?)
          HostMatchesNeed(contest, refused: send)
        else if (waitingFor(contest) == null && _needsHost(contest))
          HostMatchesNeed(contest),
    ];
  }

  bool _needsHost(EventContest contest) => switch (contest.status) {
    EventContestStatus.disputed => true,
    EventContestStatus.reported =>
      contest.stage != EventContestStage.turn || marksOf(contest).isEmpty,
    _ => false,
  };

  List<HostMatchesPlace> get places {
    final board = this.board;
    if (board == null) return const [];
    final onNow = board.onNow;
    final upNext = board.upNext;
    return [
      for (final place in board.resources)
        (
          place: place,
          on: onNow
              .where((contest) => contest.resourceUnitId == place.id)
              .firstOrNull,
          next: upNext
              .where((contest) => contest.resourceUnitId == place.id)
              .firstOrNull,
        ),
    ];
  }

  /// Everything that is over, the latest first. A match that already shows
  /// in [needs] is not repeated here.
  List<EventContest> get done {
    final board = this.board;
    if (board == null) return const [];
    final waiting = {for (final need in needs) need.contest.id};
    final over = [
      for (final contest in board.contests)
        if (!waiting.contains(contest.id) &&
            (contest.status.isOver ||
                contest.status == EventContestStatus.reported))
          contest,
    ];
    DateTime when(EventContest contest) => contest.startsAt ?? board.startsAt;
    return over..sort((a, b) => when(b).compareTo(when(a)));
  }

  /// The next one the host can send on, and where: its own court when that
  /// is free, else the first free one. Nobody still playing is called again.
  ({EventContest contest, EventContestResource place})? get next {
    final board = this.board;
    if (board == null) return null;
    final playing = {
      if (!board.hasTurns)
        for (final contest in board.onNow) ...contest.sideEntryIds,
    };
    final free = [
      for (final place in places)
        // Calling a turn ends the one on stage.
        if (board.hasTurns || place.on == null) place.place,
    ];
    if (free.isEmpty) return null;
    final contest = board.upNext
        .where((contest) => !contest.sideEntryIds.any(playing.contains))
        .firstOrNull;
    if (contest == null) return null;
    return (
      contest: contest,
      place: free.firstWhere(
        (place) => place.id == contest.resourceUnitId,
        orElse: () => free.first,
      ),
    );
  }

  /// Who is due soon or already called and has not fully checked in.
  List<HostMatchesMissing> missing(DateTime now) {
    final board = this.board;
    if (board == null) return const [];
    final due = [
      ...board.onNow,
      for (final contest in board.upNext)
        if (contest.startsAt case final at?
            when at.difference(now).inMinutes <= dueSoonMinutes)
          contest,
    ];
    final seen = <String>{};
    return [
      for (final contest in due)
        for (final entryId in contest.sideEntryIds)
          if (board.entry(entryId) case final entry?
              when !entry.withdrawn && seen.add(entryId))
            if (people[entryId] ?? const <String>[] case final people
                when people.any((id) => !checkedIn.contains(id)))
              HostMatchesMissing(
                entry: entry,
                contest: contest,
                here: people.where(checkedIn.contains).length,
                people: people.length,
              ),
    ];
  }

  /// Everyone marked as a no-show, who can still come back.
  List<EventContestEntry> get noShows => [
    ...?board?.entries.where((entry) => entry.withdrawn),
  ];

  /// Nothing is left to call, play or score.
  bool get allPlayed =>
      board?.contests.every(
        (contest) =>
            contest.status.isOver ||
            (contest.stage == EventContestStage.turn &&
                contest.status == EventContestStatus.reported),
      ) ??
      false;

  /// The judges' marks wait for the host to show them.
  bool get canReveal =>
      allPlayed && (board?.isJudged ?? false) && !board!.revealed;

  /// Turns that would get no place, as nobody marked them.
  int get withoutMarks =>
      board?.contests
          .where(
            (contest) =>
                contest.status == EventContestStatus.reported &&
                marksOf(contest).isEmpty,
          )
          .length ??
      0;

  /// The schedule can start sooner: nothing is on, and the next one waits
  /// though the event has begun or could begin with it.
  bool canBringForward(DateTime now, {required DateTime eventStart}) {
    final board = this.board;
    if (board == null || board.onNow.isNotEmpty) return false;
    final startsAt = board.upNext.firstOrNull?.startsAt;
    final soonest = now.isBefore(eventStart) ? eventStart : now;
    return startsAt != null && startsAt.difference(soonest).inMinutes >= 5;
  }
}
