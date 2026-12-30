/// How an event moves on: `definitions/progression` in
/// contracts/shared/event_run_settings.schema.json.
enum EventProgressionKind {
  continuous,
  rounds,
  pools,
  knockout,
  poolsThenKnockout,
  turns;

  bool get hasPools => this == pools || this == poolsThenKnockout;
  bool get hasKnockout => this == knockout || this == poolsThenKnockout;

  /// Two sides meet, on one court after another.
  bool get hasMatches => hasPools || hasKnockout;

  /// The event has a draw: matches, or turns on a stage.
  bool get hasContests => hasMatches || this == turns;
}

/// How an event moves on, with the numbers its kind uses. Numbers another
/// kind uses are kept while the host is choosing, and never saved.
class EventProgression {
  const EventProgression({
    required this.kind,
    this.poolSize = 4,
    this.advancePerPool = 2,
    this.thirdPlace = false,
    this.matchMinutes = 15,
    this.turnMinutes = 5,
    this.changeoverMinutes = 2,
  });

  factory EventProgression.fromJson(Map<String, dynamic> json) {
    const usual = EventProgression(kind: EventProgressionKind.continuous);
    int read(String field, int fallback) =>
        (json[field] as num?)?.toInt() ?? fallback;
    return EventProgression(
      // A kind this build does not know has no draw it could show.
      kind:
          EventProgressionKind.values.asNameMap()[json['kind']] ??
          EventProgressionKind.continuous,
      poolSize: read('poolSize', usual.poolSize),
      advancePerPool: read('advancePerPool', usual.advancePerPool),
      thirdPlace: json['thirdPlace'] as bool? ?? usual.thirdPlace,
      matchMinutes: read('matchMinutes', usual.matchMinutes),
      turnMinutes: read('turnMinutes', usual.turnMinutes),
      changeoverMinutes: read('changeoverMinutes', usual.changeoverMinutes),
    );
  }

  final EventProgressionKind kind;
  final int poolSize;
  final int advancePerPool;
  final bool thirdPlace;
  final int matchMinutes;
  final int turnMinutes;
  final int changeoverMinutes;

  /// How long one match or turn is planned to take; null without a draw.
  int? get contestMinutes => kind == EventProgressionKind.turns
      ? turnMinutes
      : kind.hasMatches
      ? matchMinutes
      : null;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    if (kind.hasPools) 'poolSize': poolSize,
    if (kind == EventProgressionKind.poolsThenKnockout)
      'advancePerPool': advancePerPool,
    if (kind.hasKnockout) 'thirdPlace': thirdPlace,
    if (kind.hasMatches) 'matchMinutes': matchMinutes,
    if (kind == EventProgressionKind.turns) 'turnMinutes': turnMinutes,
    if (kind.hasContests) 'changeoverMinutes': changeoverMinutes,
  };

  EventProgression copyWith({
    EventProgressionKind? kind,
    int? poolSize,
    int? advancePerPool,
    bool? thirdPlace,
    int? matchMinutes,
    int? turnMinutes,
    int? changeoverMinutes,
  }) => EventProgression(
    kind: kind ?? this.kind,
    poolSize: poolSize ?? this.poolSize,
    advancePerPool: advancePerPool ?? this.advancePerPool,
    thirdPlace: thirdPlace ?? this.thirdPlace,
    matchMinutes: matchMinutes ?? this.matchMinutes,
    turnMinutes: turnMinutes ?? this.turnMinutes,
    changeoverMinutes: changeoverMinutes ?? this.changeoverMinutes,
  );

  @override
  bool operator ==(Object other) =>
      other is EventProgression &&
      other.kind == kind &&
      other.poolSize == poolSize &&
      other.advancePerPool == advancePerPool &&
      other.thirdPlace == thirdPlace &&
      other.matchMinutes == matchMinutes &&
      other.turnMinutes == turnMinutes &&
      other.changeoverMinutes == changeoverMinutes;

  @override
  int get hashCode => Object.hash(
    kind,
    poolSize,
    advancePerPool,
    thirdPlace,
    matchMinutes,
    turnMinutes,
    changeoverMinutes,
  );
}

/// What an event records: `definitions/result` in
/// contracts/shared/event_run_settings.schema.json.
enum EventResultKind { none, completion, points, rank, match, judged }

class EventResultSettings {
  const EventResultSettings({
    required this.kind,
    this.allowDraw = false,
    this.minimumMark = 0,
    this.maximumMark = 10,
  });

  factory EventResultSettings.fromJson(Map<String, dynamic> json) =>
      EventResultSettings(
        kind:
            EventResultKind.values.asNameMap()[json['kind']] ??
            EventResultKind.none,
        allowDraw: json['allowDraw'] as bool? ?? false,
        minimumMark: (json['minimumMark'] as num?)?.toInt() ?? 0,
        maximumMark: (json['maximumMark'] as num?)?.toInt() ?? 10,
      );

  final EventResultKind kind;
  final bool allowDraw;
  final int minimumMark;
  final int maximumMark;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    if (kind == EventResultKind.match) 'allowDraw': allowDraw,
    if (kind == EventResultKind.judged) ...{
      'minimumMark': minimumMark,
      'maximumMark': maximumMark,
    },
  };

  EventResultSettings copyWith({
    EventResultKind? kind,
    bool? allowDraw,
    int? minimumMark,
    int? maximumMark,
  }) => EventResultSettings(
    kind: kind ?? this.kind,
    allowDraw: allowDraw ?? this.allowDraw,
    minimumMark: minimumMark ?? this.minimumMark,
    maximumMark: maximumMark ?? this.maximumMark,
  );

  @override
  bool operator ==(Object other) =>
      other is EventResultSettings &&
      other.kind == kind &&
      other.allowDraw == allowDraw &&
      other.minimumMark == minimumMark &&
      other.maximumMark == maximumMark;

  @override
  int get hashCode => Object.hash(kind, allowDraw, minimumMark, maximumMark);
}

/// Whether hosts can turn on messages to guests. Off until what they cost is
/// agreed; the server sends nothing while `EVENT_RUN_UPDATES_ENABLED` is off,
/// so the two are turned on together.
const eventRunMessagesOffered = false;

/// What an event tells each guest by itself: `definitions/messages` in
/// contracts/shared/event_run_settings.schema.json.
enum EventRunMessage {
  start,
  upNext,
  results;

  /// Leaves out a kind this build does not know.
  static Set<EventRunMessage> fromJson(Object? json) => {
    for (final name in json is List ? json : const <Object?>[])
      ?values.asNameMap()[name],
  };

  static List<String> toJson(Set<EventRunMessage> messages) => [
    for (final message in values)
      if (messages.contains(message)) message.name,
  ];
}
