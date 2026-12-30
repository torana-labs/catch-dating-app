import 'package:catch_live/domain/event_contest_board.dart';

/// When the fixture events begin; every other time counts minutes from here.
final contestFixtureStart = DateTime(2026, 8, 16, 9);

/// The clock both fixture boards are drawn for: 10:41 AM.
final contestFixtureNow = contestFixtureAt(101);

DateTime contestFixtureAt(int minutes) =>
    contestFixtureStart.add(Duration(minutes: minutes));

typedef EventContestJson = Map<String, dynamic>;

/// A doubles tournament mid-morning, as the server stores it: two pools of
/// four on three courts, then semifinals, a final and third place.
EventContestJson matchBoardData({
  bool shown = true,
  bool begun = true,
  Set<String> withdrawn = const {},
}) {
  var order = 0;
  EventContestJson match(
    String a,
    String b, {
    String status = 'scheduled',
    int? court,
    int? at,
    List<int>? scores,
    Map<String, List<int>> reports = const {},
  }) {
    final live = begun || status == 'scheduled' || status == 'waiting';
    return _contest(
      id: 'pool-$a-$b',
      stage: 'pool',
      poolIndex: const {'lob', 'ducks', 'thunder', 'feet'}.contains(a) ? 0 : 1,
      order: order++,
      sides: [_side(a), _side(b)],
      status: live ? status : 'scheduled',
      court: court,
      at: at,
      scores: live ? scores : null,
      winner: live && scores != null ? (scores[0] > scores[1] ? a : b) : null,
      reports: live ? reports : const {},
    );
  }

  EventContestJson knockout(
    String id,
    int round,
    int order,
    List<EventContestJson> sides, {
    required int court,
    required int at,
  }) => _contest(
    id: id,
    stage: 'knockout',
    roundIndex: round,
    order: order,
    sides: sides,
    status: 'waiting',
    court: court,
    at: at,
  );

  return _board(
    shown: shown,
    progression: const {
      'kind': 'poolsThenKnockout',
      'poolSize': 4,
      'advancePerPool': 2,
      'thirdPlace': true,
      'matchMinutes': 15,
      'changeoverMinutes': 2,
    },
    result: const {'kind': 'match', 'allowDraw': false},
    endsAt: 184,
    entries: const {
      'lob': 'Lob Goblins',
      'ducks': 'Wobbly Ducks',
      'thunder': 'Quiet Thunder',
      'feet': 'Two Left Feet',
      'cardigans': 'Loud Cardigans',
      'teapots': 'Tall Teapots',
      'otters': 'Brisk Otters',
      'biscuits': 'Soggy Biscuits',
    },
    withdrawn: withdrawn,
    resources: const {
      'court-1': 'Court 1',
      'court-2': 'Court 2',
      'court-3': 'Court 3',
    },
    contests: [
      match('lob', 'ducks', status: 'final', court: 1, at: 0, scores: [11, 8]),
      match(
        'feet',
        'thunder',
        status: 'final',
        court: 3,
        at: 0,
        scores: [11, 7],
      ),
      match(
        'cardigans',
        'biscuits',
        status: 'final',
        court: 2,
        at: 0,
        scores: [11, 9],
      ),
      match(
        'ducks',
        'thunder',
        status: 'reported',
        court: 2,
        at: 80,
        reports: {
          'thunder': [7, 11],
        },
      ),
      match('lob', 'feet', status: 'called', court: 1, at: 80),
      match('cardigans', 'teapots', status: 'called', court: 3, at: 89),
      match('otters', 'biscuits', court: 2, at: 101),
      match('lob', 'thunder', court: 1, at: 106),
      match('cardigans', 'otters', court: 3, at: 106),
      match('ducks', 'feet', court: 2, at: 118),
      match('teapots', 'biscuits', court: 3, at: 123),
      match('teapots', 'otters', court: 1, at: 135),
      knockout('semi-1', 0, 0, [_side(null), _side(null)], court: 1, at: 152),
      knockout('semi-2', 0, 1, [_side(null), _side(null)], court: 2, at: 152),
      knockout(
        'third',
        1,
        1,
        [
          _side(null, from: 'semi-1', takes: 'loser'),
          _side(null, from: 'semi-2', takes: 'loser'),
        ],
        court: 2,
        at: 169,
      ),
      knockout(
        'final',
        1,
        0,
        [
          _side(null, from: 'semi-1', takes: 'winner'),
          _side(null, from: 'semi-2', takes: 'winner'),
        ],
        court: 1,
        at: 169,
      ),
    ],
    pools: begun
        ? [
            [
              _row('feet', 1, played: 1, won: 1, scored: 11, conceded: 7),
              _row('lob', 2, played: 1, won: 1, scored: 11, conceded: 8),
              _row('ducks', 3, played: 1, scored: 8, conceded: 11),
              _row('thunder', 4, played: 1, scored: 7, conceded: 11),
            ],
            [
              _row('cardigans', 1, played: 1, won: 1, scored: 11, conceded: 9),
              _row('teapots', 2),
              _row('otters', 3),
              _row('biscuits', 4, played: 1, scored: 9, conceded: 11),
            ],
          ]
        : [
            [
              for (final (index, id) in const [
                'lob',
                'ducks',
                'thunder',
                'feet',
              ].indexed)
                _row(id, index + 1),
            ],
            [
              for (final (index, id) in const [
                'cardigans',
                'teapots',
                'otters',
                'biscuits',
              ].indexed)
                _row(id, index + 1),
            ],
          ],
  );
}

/// A demo day mid-morning, as the server stores it: five teams on one stage,
/// the third on now. [revealed] puts the judges' marks out.
EventContestJson turnBoardData({bool shown = true, bool revealed = false}) {
  const teams = {
    'lantern': 'Paper Lantern',
    'kettle': 'Loose Kettle',
    'compass': 'Pocket Compass',
    'harbor': 'Tin Harbor',
    'meadow': 'Second Meadow',
  };
  const marks = {
    'lantern': 7.5,
    'kettle': 8.5,
    'compass': 9,
    'harbor': 6,
    'meadow': 7,
  };
  final ranked = [...teams.keys]
    ..sort((a, b) => marks[b]!.compareTo(marks[a]!));
  return _board(
    shown: shown,
    revealed: revealed,
    progression: const {
      'kind': 'turns',
      'turnMinutes': 5,
      'changeoverMinutes': 2,
    },
    result: const {'kind': 'judged', 'minimumMark': 0, 'maximumMark': 10},
    endsAt: 119,
    entries: teams,
    resources: const {'stage-1': 'Stage'},
    contests: [
      for (final (index, id) in teams.keys.indexed)
        _contest(
          id: 'turn-$id',
          stage: 'turn',
          order: index,
          sides: [_side(id)],
          status: revealed
              ? 'final'
              : index < 2
              ? 'reported'
              : index == 2
              ? 'called'
              : 'scheduled',
          resource: 'stage-1',
          at: 84 + index * 7,
          scores: revealed ? [marks[id]!] : null,
        ),
    ],
    placings: [
      if (revealed)
        for (final (index, id) in ranked.indexed)
          {'entryId': id, 'place': index + 1},
    ],
  );
}

EventContestBoard matchBoard({
  bool shown = true,
  bool begun = true,
  Set<String> withdrawn = const {},
}) => EventContestBoard.fromData(
  matchBoardData(shown: shown, begun: begun, withdrawn: withdrawn),
);

EventContestBoard turnBoard({bool shown = true, bool revealed = false}) =>
    EventContestBoard.fromData(turnBoardData(shown: shown, revealed: revealed));

EventContestJson _board({
  required bool shown,
  bool revealed = false,
  required EventContestJson progression,
  required EventContestJson result,
  required int endsAt,
  required Map<String, String> entries,
  Set<String> withdrawn = const {},
  required Map<String, String> resources,
  required List<EventContestJson> contests,
  List<List<EventContestJson>> pools = const [],
  List<EventContestJson> placings = const [],
}) => {
  'eventId': 'event-1',
  'organizerId': 'org-1',
  'revision': 7,
  'shownAt': shown ? contestFixtureStart : null,
  'revealedAt': revealed ? contestFixtureNow : null,
  'progression': progression,
  'result': result,
  'startsAtMillis': contestFixtureStart.millisecondsSinceEpoch,
  'endsAtMillis': contestFixtureAt(endsAt).millisecondsSinceEpoch,
  'entries': [
    for (final MapEntry(:key, :value) in entries.entries)
      {'entryId': key, 'name': value, 'withdrawn': withdrawn.contains(key)},
  ],
  'resources': [
    for (final MapEntry(:key, :value) in resources.entries)
      {'id': key, 'label': value},
  ],
  'knockoutSeeds': null,
  'contests': contests,
  'pools': [
    for (final (index, rows) in pools.indexed) {'index': index, 'rows': rows},
  ],
  'placings': placings,
};

EventContestJson _contest({
  required String id,
  required String stage,
  int? poolIndex,
  int roundIndex = 0,
  required int order,
  required List<EventContestJson> sides,
  required String status,
  int? court,
  String? resource,
  int? at,
  List<num>? scores,
  String? winner,
  Map<String, List<int>> reports = const {},
}) => {
  'id': id,
  'stage': stage,
  'poolIndex': poolIndex,
  'roundIndex': roundIndex,
  'order': order,
  'sides': sides,
  'status': status,
  'resourceUnitId': resource ?? (court == null ? null : 'court-$court'),
  'startsAtMillis': at == null
      ? null
      : contestFixtureAt(at).millisecondsSinceEpoch,
  'endsAtMillis': at == null
      ? null
      : contestFixtureAt(at + 15).millisecondsSinceEpoch,
  'reports': [
    for (final MapEntry(:key, :value) in reports.entries)
      {'entryId': key, 'scores': value},
  ],
  'scores': scores,
  'winnerEntryId': winner,
};

EventContestJson _side(String? entryId, {String? from, String? takes}) => {
  'entryId': entryId,
  'fromContestId': from,
  'takes': takes,
};

EventContestJson _row(
  String entryId,
  int place, {
  int played = 0,
  int won = 0,
  int scored = 0,
  int conceded = 0,
}) => {
  'entryId': entryId,
  'place': place,
  'played': played,
  'won': won,
  'points': won * 2,
  'scored': scored,
  'conceded': conceded,
  'separatedByDraw': false,
};
