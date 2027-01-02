import 'package:catch_formats/formats.dart';

/// Which part of the event a match or turn belongs to.
enum EventContestStage { pool, knockout, turn }

/// Where one match or turn stands; the server moves it on.
enum EventContestStatus {
  /// A side isn't known yet.
  waiting,
  scheduled,

  /// The host sent them on.
  called,

  /// One side entered the score, or a turn is over and not yet marked.
  reported,

  /// The two sides entered different scores.
  disputed,

  /// Settled.
  finished,

  /// Somebody left, so the other side goes through.
  walkover,
  cancelled;

  bool get isOver => this == finished || this == walkover || this == cancelled;

  /// Before anyone was sent on.
  bool get isAhead => this == waiting || this == scheduled;
}

/// One entry in the draw: a person, a pair or a team.
class EventContestEntry {
  const EventContestEntry({
    required this.entryId,
    required this.name,
    this.withdrawn = false,
  });

  final String entryId;
  final String name;

  /// Left, or never came.
  final bool withdrawn;
}

/// A court, or the stage.
class EventContestResource {
  const EventContestResource({required this.id, required this.label});

  final String id;
  final String label;
}

/// One side of a match, or whose turn it is.
class EventContestSide {
  const EventContestSide({
    this.entryId,
    this.fromContestId,
    this.takesLoser = false,
  });

  /// Null until it is known.
  final String? entryId;

  /// The match that decides it.
  final String? fromContestId;

  /// Whether that match's loser comes here, as in the match for third place.
  final bool takesLoser;
}

/// The score one side entered, in the order of the match's sides.
class EventContestReport {
  const EventContestReport({required this.entryId, required this.scores});

  final String entryId;
  final List<int> scores;
}

/// One match, or one turn on the stage.
class EventContest {
  const EventContest({
    required this.id,
    required this.stage,
    required this.sides,
    required this.status,
    this.poolIndex,
    this.roundIndex = 0,
    this.order = 0,
    this.resourceUnitId,
    this.startsAt,
    this.endsAt,
    this.reports = const [],
    this.scores,
    this.winnerEntryId,
  });

  final String id;
  final EventContestStage stage;
  final int? poolIndex;
  final int roundIndex;
  final int order;
  final List<EventContestSide> sides;
  final EventContestStatus status;
  final String? resourceUnitId;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final List<EventContestReport> reports;

  /// The final score, or a turn's combined mark, which has decimals.
  final List<num>? scores;
  final String? winnerEntryId;

  /// The same contest with its times on another clock; see
  /// [EventContestBoard.onClock].
  EventContest _onClock(DateTime Function(DateTime instant) localTime) =>
      EventContest(
        id: id,
        stage: stage,
        sides: sides,
        status: status,
        poolIndex: poolIndex,
        roundIndex: roundIndex,
        order: order,
        resourceUnitId: resourceUnitId,
        startsAt: switch (startsAt) {
          null => null,
          final at => localTime(at),
        },
        endsAt: switch (endsAt) {
          null => null,
          final at => localTime(at),
        },
        reports: reports,
        scores: scores,
        winnerEntryId: winnerEntryId,
      );

  /// The sides that are known, in order: what a command says it saw.
  List<String> get sideEntryIds => [for (final side in sides) ?side.entryId];

  bool get isForThirdPlace => sides.any((side) => side.takesLoser);

  List<int>? reportBy(String? entryId) =>
      reports.where((report) => report.entryId == entryId).firstOrNull?.scores;
}

/// One entry's line in a pool's table.
class EventContestPoolRow {
  const EventContestPoolRow({
    required this.entryId,
    required this.place,
    required this.played,
    required this.won,
    required this.points,
    required this.scored,
    required this.conceded,
    this.separatedByDraw = false,
  });

  final String entryId;
  final int place;
  final int played;
  final int won;
  final int points;
  final int scored;
  final int conceded;

  /// Level on everything, so the order of the draw decided it.
  final bool separatedByDraw;
}

class EventContestPlacing {
  const EventContestPlacing({required this.entryId, required this.place});

  final String entryId;
  final int place;
}

/// Every match or stage turn of one event, as `eventContests/{eventId}`
/// holds it: who plays whom, where, when, the results and the tables.
class EventContestBoard {
  const EventContestBoard({
    required this.eventId,
    required this.revision,
    required this.progression,
    required this.result,
    required this.startsAt,
    required this.endsAt,
    required this.entries,
    required this.resources,
    required this.contests,
    this.pools = const [],
    this.placings = const [],
    this.shown = false,
    this.revealed = false,
    this.knockoutBegun = false,
  });

  /// Reads the document strictly: half a board must never show.
  factory EventContestBoard.fromData(Map<String, dynamic> data) {
    try {
      return EventContestBoard(
        eventId: data['eventId'] as String,
        revision: data['revision'] as int,
        shown: data['shownAt'] != null,
        revealed: data['revealedAt'] != null,
        progression: EventProgression.fromJson(_map(data['progression'])),
        result: EventResultSettings.fromJson(_map(data['result'])),
        startsAt: _time(data['startsAtMillis'])!,
        endsAt: _time(data['endsAtMillis'])!,
        entries: _list(
          data['entries'],
          (entry) => EventContestEntry(
            entryId: entry['entryId'] as String,
            name: entry['name'] as String,
            withdrawn: entry['withdrawn'] as bool,
          ),
        ),
        resources: _list(
          data['resources'],
          (resource) => EventContestResource(
            id: resource['id'] as String,
            label: resource['label'] as String,
          ),
        ),
        knockoutBegun: data['knockoutSeeds'] != null,
        contests: _list(data['contests'], _contest),
        pools: [
          for (final pool in data['pools'] as List<Object?>)
            _list(
              _map(pool)['rows'],
              (row) => EventContestPoolRow(
                entryId: row['entryId'] as String,
                place: row['place'] as int,
                played: row['played'] as int,
                won: row['won'] as int,
                points: row['points'] as int,
                scored: row['scored'] as int,
                conceded: row['conceded'] as int,
                separatedByDraw: row['separatedByDraw'] as bool,
              ),
            ),
        ],
        placings: _list(
          data['placings'],
          (placing) => EventContestPlacing(
            entryId: placing['entryId'] as String,
            place: placing['place'] as int,
          ),
        ),
      );
    } on TypeError {
      throw const FormatException('Invalid event matches.');
    }
  }

  final String eventId;
  final int revision;

  /// Whether guests can see it.
  final bool shown;

  /// Whether the judges' marks are out.
  final bool revealed;
  final EventProgression progression;
  final EventResultSettings result;
  final DateTime startsAt;

  /// When the last match or turn is planned to end.
  final DateTime endsAt;
  final List<EventContestEntry> entries;
  final List<EventContestResource> resources;

  /// Pool results can't change once the knockout was drawn from them.
  final bool knockoutBegun;
  final List<EventContest> contests;

  /// Each pool's table, best first.
  final List<List<EventContestPoolRow>> pools;
  final List<EventContestPlacing> placings;

  /// The same board with every time read on the event's own clock, so a phone
  /// in another time zone says and picks the same hours. [localTime] is the
  /// event's `localTime`; the instants stay what they are.
  EventContestBoard onClock(DateTime Function(DateTime instant) localTime) =>
      EventContestBoard(
        eventId: eventId,
        revision: revision,
        progression: progression,
        result: result,
        startsAt: localTime(startsAt),
        endsAt: localTime(endsAt),
        entries: entries,
        resources: resources,
        contests: [for (final contest in contests) contest._onClock(localTime)],
        pools: pools,
        placings: placings,
        shown: shown,
        revealed: revealed,
        knockoutBegun: knockoutBegun,
      );

  bool get isJudged => result.kind == EventResultKind.judged;

  bool get hasTurns => progression.kind == EventProgressionKind.turns;

  /// Whether anything was sent on or settled, after which the draw stays.
  bool get hasBegun => contests.any(
    (contest) =>
        !contest.status.isAhead &&
        contest.status != EventContestStatus.walkover &&
        contest.status != EventContestStatus.cancelled,
  );

  EventContestEntry? entry(String? entryId) =>
      entries.where((entry) => entry.entryId == entryId).firstOrNull;

  EventContest? contest(String? id) =>
      contests.where((contest) => contest.id == id).firstOrNull;

  /// The court or stage a match or turn is on.
  String? placeOf(EventContest contest) => resources
      .where((resource) => resource.id == contest.resourceUnitId)
      .firstOrNull
      ?.label;

  /// On now, in court order.
  List<EventContest> get onNow {
    final courts = {
      for (final (index, resource) in resources.indexed) resource.id: index,
    };
    int courtOf(EventContest contest) =>
        courts[contest.resourceUnitId] ?? resources.length;
    return _where(EventContestStatus.called)
      ..sort((a, b) => courtOf(a).compareTo(courtOf(b)));
  }

  /// Everything with a time, soonest first.
  List<EventContest> get upNext =>
      _where(EventContestStatus.scheduled)..sort((a, b) {
        final byTime = (a.startsAt ?? endsAt).compareTo(b.startsAt ?? endsAt);
        return byTime != 0 ? byTime : a.order.compareTo(b.order);
      });

  List<EventContest> _where(EventContestStatus status) => [
    for (final contest in contests)
      if (contest.status == status) contest,
  ];

  /// Whole minutes until one on now should end; below zero once it runs over.
  int? minutesLeft(EventContest contest, DateTime now) {
    final startsAt = contest.startsAt;
    final minutes = progression.contestMinutes;
    if (contest.status != EventContestStatus.called ||
        startsAt == null ||
        minutes == null) {
      return null;
    }
    final left = startsAt.add(Duration(minutes: minutes)).difference(now);
    return (left.inMilliseconds / Duration.millisecondsPerMinute).ceil();
  }

  /// Whether a score settles a match under the event's setting for a draw.
  bool decides(List<int> scores) =>
      scores.first != scores.last ||
      (result.kind == EventResultKind.match && result.allowDraw);

  /// The knockout by round, the final last, without the match for third place.
  List<List<EventContest>> get knockoutRounds {
    final rounds = <int, List<EventContest>>{};
    for (final contest in contests) {
      if (contest.stage != EventContestStage.knockout ||
          contest.isForThirdPlace) {
        continue;
      }
      rounds.putIfAbsent(contest.roundIndex, () => []).add(contest);
    }
    return [
      for (final index in rounds.keys.toList()..sort())
        rounds[index]!..sort((a, b) => a.order.compareTo(b.order)),
    ];
  }

  EventContest? get thirdPlace =>
      contests.where((contest) => contest.isForThirdPlace).firstOrNull;

  /// The final places, best first.
  List<EventContestPlacing> get finalPlaces =>
      [...placings]..sort((a, b) => a.place.compareTo(b.place));

  /// What the judges gave one entry's turn, once the results are out.
  num? markOf(String entryId) => contests
      .where(
        (contest) =>
            contest.stage == EventContestStage.turn &&
            contest.sideEntryIds.contains(entryId),
      )
      .firstOrNull
      ?.scores
      ?.firstOrNull;

  /// How many turns come before this one, the one on stage included.
  int turnsBefore(EventContest contest) => contests
      .where(
        (other) =>
            other.stage == EventContestStage.turn &&
            other.order < contest.order &&
            (other.status == EventContestStatus.scheduled ||
                other.status == EventContestStatus.called),
      )
      .length;
}

/// One judge's mark for one entry.
class EventContestMark {
  const EventContestMark({
    required this.entryId,
    required this.scorerUid,
    required this.mark,
    this.note,
  });

  factory EventContestMark.fromData(Map<String, dynamic> data) {
    if (data case {
      'entryId': final String entryId,
      'scorerUid': final String scorerUid,
      'mark': final num mark,
    }) {
      return EventContestMark(
        entryId: entryId,
        scorerUid: scorerUid,
        mark: mark,
        note: data['note'] as String?,
      );
    }
    throw const FormatException('Invalid mark.');
  }

  final String entryId;
  final String scorerUid;
  final num mark;
  final String? note;
}

EventContest _contest(Map<String, dynamic> data) => EventContest(
  id: data['id'] as String,
  stage: EventContestStage.values.byName(data['stage'] as String),
  poolIndex: data['poolIndex'] as int?,
  roundIndex: data['roundIndex'] as int,
  order: data['order'] as int,
  sides: _list(
    data['sides'],
    (side) => EventContestSide(
      entryId: side['entryId'] as String?,
      fromContestId: side['fromContestId'] as String?,
      takesLoser: side['takes'] == 'loser',
    ),
  ),
  status: switch (data['status'] as String) {
    'final' => EventContestStatus.finished,
    final status => EventContestStatus.values.byName(status),
  },
  resourceUnitId: data['resourceUnitId'] as String?,
  startsAt: _time(data['startsAtMillis']),
  endsAt: _time(data['endsAtMillis']),
  reports: _list(
    data['reports'],
    (report) => EventContestReport(
      entryId: report['entryId'] as String,
      scores: List.unmodifiable((report['scores'] as List).cast<int>()),
    ),
  ),
  scores: (data['scores'] as List?)?.cast<num>(),
  winnerEntryId: data['winnerEntryId'] as String?,
);

Map<String, dynamic> _map(Object? value) =>
    (value! as Map<Object?, Object?>).cast<String, dynamic>();

List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) read) =>
    List.unmodifiable(
      (value! as List<Object?>).map((item) => read(_map(item))),
    );

DateTime? _time(Object? millis) => millis == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch((millis as num).toInt());
