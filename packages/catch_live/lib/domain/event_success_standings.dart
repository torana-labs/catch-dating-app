import 'package:catch_formats/formats.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';

final class EventSuccessOutcomeUnit {
  const EventSuccessOutcomeUnit({required this.id, required this.label});

  final String id;
  final String label;
}

final class EventSuccessStandings {
  const EventSuccessStandings({
    required this.id,
    required this.eventId,
    required this.organizerId,
    required this.unitOutcome,
    required this.revision,
    required this.latestRoundIndex,
    required this.rounds,
    required this.entries,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EventSuccessStandings.fromJson(Map<String, dynamic> json) {
    final outcomeName = json['unitOutcome'] as String?;
    final unitOutcome = switch (outcomeName) {
      'score' => EventSuccessUnitOutcome.score,
      'rank' => EventSuccessUnitOutcome.rank,
      _ => throw const FormatException('Invalid standings unit outcome.'),
    };
    return EventSuccessStandings(
      id: json['id'] as String,
      eventId: json['eventId'] as String,
      organizerId: json['organizerId'] as String,
      unitOutcome: unitOutcome,
      revision: json['revision'] as int,
      latestRoundIndex: json['latestRoundIndex'] as int,
      rounds: (json['rounds'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (round) => EventSuccessStandingRound.fromJson(
              Map<String, dynamic>.from(round),
            ),
          )
          .toList(growable: false),
      entries: _standingEntries(json['entries']),
      createdAt: dateTimeFromFirestoreValue(
        json['createdAt'],
        field: 'createdAt',
      ),
      updatedAt: dateTimeFromFirestoreValue(
        json['updatedAt'],
        field: 'updatedAt',
      ),
    );
  }

  /// The board of a night that records who finished. The server keeps no
  /// standings for those, so it is read from the rounds the host saved: an
  /// entry's value is how many rounds that group has finished.
  factory EventSuccessStandings.fromCompletionRounds(
    Map<String, dynamic> json,
  ) {
    if (json['unitOutcome'] != EventSuccessUnitOutcome.completion.name) {
      throw const FormatException('Saved outcomes do not record completion.');
    }
    final saved = [
      for (final round in json['rounds'] as List<dynamic>? ?? const [])
        (
          roundIndex: (round as Map)['roundIndex'] as int,
          entries: [
            for (final entry in round['entries'] as List<dynamic>)
              EventSuccessCompletionOutcomeInput(
                unitId: (entry as Map)['unitId'] as String,
                unitLabel: entry['unitLabel'] as String,
                completed: entry['completed'] as bool,
              ),
          ],
        ),
    ];
    final rounds = eventSuccessCompletionRounds(saved);
    return EventSuccessStandings(
      id: json['id'] as String,
      eventId: json['eventId'] as String,
      organizerId: json['organizerId'] as String,
      unitOutcome: EventSuccessUnitOutcome.completion,
      revision: json['revision'] as int,
      latestRoundIndex: rounds.isEmpty ? -1 : rounds.last.roundIndex,
      rounds: rounds,
      entries: rounds.isEmpty ? const [] : rounds.last.entries,
      createdAt: dateTimeFromFirestoreValue(
        json['createdAt'],
        field: 'createdAt',
      ),
      updatedAt: dateTimeFromFirestoreValue(
        json['updatedAt'],
        field: 'updatedAt',
      ),
    );
  }

  final String id;
  final String eventId;
  final String organizerId;
  final EventSuccessUnitOutcome unitOutcome;
  final int revision;
  final int latestRoundIndex;
  final List<EventSuccessStandingRound> rounds;
  final List<EventSuccessStandingEntry> entries;
  final DateTime createdAt;
  final DateTime updatedAt;

  EventSuccessStandingRound? throughRound(int roundIndex) {
    EventSuccessStandingRound? result;
    for (final round in rounds) {
      if (round.roundIndex <= roundIndex &&
          (result == null || round.roundIndex > result.roundIndex)) {
        result = round;
      }
    }
    return result;
  }

  Map<String, Object?> toJson() => {
    'eventId': eventId,
    'organizerId': organizerId,
    'unitOutcome': unitOutcome.name,
    'revision': revision,
    'latestRoundIndex': latestRoundIndex,
    'rounds': rounds.map((round) => round.toJson()).toList(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
    'createdAt': firestoreTimestampFromDateTime(createdAt),
    'updatedAt': firestoreTimestampFromDateTime(updatedAt),
  };
}

final class EventSuccessStandingRound {
  const EventSuccessStandingRound({
    required this.roundIndex,
    required this.entries,
  });

  factory EventSuccessStandingRound.fromJson(Map<String, dynamic> json) =>
      EventSuccessStandingRound(
        roundIndex: json['roundIndex'] as int,
        entries: _standingEntries(json['entries']),
      );

  final int roundIndex;
  final List<EventSuccessStandingEntry> entries;

  Map<String, Object?> toJson() => {
    'roundIndex': roundIndex,
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

final class EventSuccessStandingEntry {
  const EventSuccessStandingEntry({
    required this.unitId,
    required this.unitLabel,
    required this.position,
    required this.value,
    required this.roundsRecorded,
  });

  factory EventSuccessStandingEntry.fromJson(Map<String, dynamic> json) =>
      EventSuccessStandingEntry(
        unitId: json['unitId'] as String,
        unitLabel: json['unitLabel'] as String,
        position: json['position'] as int,
        value: json['value'] as num,
        roundsRecorded: json['roundsRecorded'] as int,
      );

  final String unitId;
  final String unitLabel;
  final int position;
  final num value;
  final int roundsRecorded;

  Map<String, Object?> toJson() => {
    'unitId': unitId,
    'unitLabel': unitLabel,
    'position': position,
    'value': value,
    'roundsRecorded': roundsRecorded,
  };
}

sealed class EventSuccessUnitOutcomeEntryInput {
  const EventSuccessUnitOutcomeEntryInput({
    required this.unitId,
    required this.unitLabel,
  });

  final String unitId;
  final String unitLabel;

  Map<String, Object?> toJson();
}

/// @feature round-places
final class EventSuccessCompletionOutcomeInput
    extends EventSuccessUnitOutcomeEntryInput {
  const EventSuccessCompletionOutcomeInput({
    required super.unitId,
    required super.unitLabel,
    required this.completed,
  });

  final bool completed;

  @override
  Map<String, Object?> toJson() => {
    'unitId': unitId,
    'unitLabel': unitLabel,
    'completed': completed,
  };
}

final class EventSuccessScoreOutcomeInput
    extends EventSuccessUnitOutcomeEntryInput {
  const EventSuccessScoreOutcomeInput({
    required super.unitId,
    required super.unitLabel,
    required this.score,
  });

  final num score;

  @override
  Map<String, Object?> toJson() => {
    'unitId': unitId,
    'unitLabel': unitLabel,
    'score': score,
  };
}

/// @feature round-places
final class EventSuccessRankOutcomeInput
    extends EventSuccessUnitOutcomeEntryInput {
  const EventSuccessRankOutcomeInput({
    required super.unitId,
    required super.unitLabel,
    required this.rank,
  });

  final int rank;

  @override
  Map<String, Object?> toJson() => {
    'unitId': unitId,
    'unitLabel': unitLabel,
    'rank': rank,
  };
}

/// The board after each saved round of a night that records who finished:
/// most rounds finished first, then by name.
List<EventSuccessStandingRound> eventSuccessCompletionRounds(
  Iterable<({int roundIndex, List<EventSuccessCompletionOutcomeInput> entries})>
  saved,
) {
  final finished = <String, int>{};
  final recorded = <String, int>{};
  return [
    for (final round
        in saved.toList()..sort((a, b) => a.roundIndex.compareTo(b.roundIndex)))
      EventSuccessStandingRound(
        roundIndex: round.roundIndex,
        entries: _completionEntries(round.entries, finished, recorded),
      ),
  ];
}

List<EventSuccessStandingEntry> _completionEntries(
  List<EventSuccessCompletionOutcomeInput> entries,
  Map<String, int> finished,
  Map<String, int> recorded,
) {
  for (final entry in entries) {
    recorded[entry.unitId] = (recorded[entry.unitId] ?? 0) + 1;
    finished[entry.unitId] =
        (finished[entry.unitId] ?? 0) + (entry.completed ? 1 : 0);
  }
  final ordered = [...entries]
    ..sort((a, b) {
      final byFinished = finished[b.unitId]!.compareTo(finished[a.unitId]!);
      return byFinished != 0 ? byFinished : a.unitLabel.compareTo(b.unitLabel);
    });
  return [
    for (final (index, entry) in ordered.indexed)
      EventSuccessStandingEntry(
        unitId: entry.unitId,
        unitLabel: entry.unitLabel,
        position: index + 1,
        value: finished[entry.unitId]!,
        roundsRecorded: recorded[entry.unitId]!,
      ),
  ];
}

List<EventSuccessStandingEntry> _standingEntries(Object? value) =>
    (value as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (entry) => EventSuccessStandingEntry.fromJson(
            Map<String, dynamic>.from(entry),
          ),
        )
        .toList(growable: false);
