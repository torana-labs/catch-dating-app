import 'package:catch_formats/formats.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where the scores screen is: still reading, entering the next round,
/// or unable to read the scoreboard.
enum HostLiveScoresStatus { loading, ready, error }

/// One team or player on tonight's scoreboard and the total so far.
@immutable
class HostLiveScoreUnit {
  const HostLiveScoreUnit({
    required this.id,
    required this.label,
    this.total = 0,
  });

  final String id;
  final String label;
  final num total;
}

/// One row the host types points into. A team is its own row; on a court a
/// row is a side, and its points count for every player on it.
@immutable
class HostLiveScoreSide {
  const HostLiveScoreSide({
    required this.id,
    required this.label,
    required this.units,
    this.total,
    this.courtIndex,
  });

  final String id;
  final String label;

  /// Who takes the points.
  final List<EventSuccessOutcomeUnit> units;

  /// A team's total so far; null for a side, whose players have their own.
  final num? total;

  /// Zero-based: court 1 is index 0.
  final int? courtIndex;
}

/// Everything the scores screen shows, as plain values.
@immutable
class HostLiveScoresState {
  const HostLiveScoresState({
    required this.status,
    this.outcome = EventSuccessUnitOutcome.score,
    this.units = const <HostLiveScoreUnit>[],
    this.courtSides,
    this.roundIndex = 0,
    this.standingsRevision = 0,
    this.liveControlRevision = 0,
    this.revealRoundIndex,
    this.countingDown = false,
    this.countdownSeconds = 0,
    this.standings = const <EventSuccessStandingEntry>[],
    this.error,
  });

  const HostLiveScoresState.loading()
    : this(status: HostLiveScoresStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static const sample = HostLiveScoresState(
    status: HostLiveScoresStatus.ready,
    units: [
      HostLiveScoreUnit(id: 'loading-1', label: CatchSkeleton.samplePersonName),
      HostLiveScoreUnit(id: 'loading-2', label: CatchSkeleton.samplePersonName),
      HostLiveScoreUnit(id: 'loading-3', label: CatchSkeleton.samplePersonName),
      HostLiveScoreUnit(id: 'loading-4', label: CatchSkeleton.samplePersonName),
    ],
  );

  final HostLiveScoresStatus status;

  /// What the host records each round: points, places or who finished.
  final EventSuccessUnitOutcome outcome;

  /// The teams or players in scoreboard order, first place first once a
  /// round counts.
  final List<HostLiveScoreUnit> units;

  /// Court games: the sides on court in the round to enter, empty until that
  /// round is sent to phones. Null when points go to the teams themselves.
  final List<HostLiveScoreSide>? courtSides;

  /// The zero-based round the host enters next.
  final int roundIndex;

  /// The scoreboard's fence for recording a round.
  final int standingsRevision;

  /// The plan's fence for the reveal.
  final int liveControlRevision;

  /// The saved round guests have not seen yet; null when there is none.
  final int? revealRoundIndex;

  /// A reveal countdown is running on the guests' phones.
  final bool countingDown;

  /// How long the reveal counts down; zero reveals at once.
  final int countdownSeconds;

  /// The scoreboard after the last saved round.
  final List<EventSuccessStandingEntry> standings;
  final Object? error;

  /// The rows the host fills in. Partners on a court share their points, but
  /// a place or a finish belongs to one player, so those split a side up.
  List<HostLiveScoreSide> get sides {
    final onCourt = courtSides;
    if (onCourt == null) {
      return [
        for (final unit in units)
          HostLiveScoreSide(
            id: unit.id,
            label: unit.label,
            units: [EventSuccessOutcomeUnit(id: unit.id, label: unit.label)],
            total: unit.total,
          ),
      ];
    }
    if (outcome == EventSuccessUnitOutcome.score) return onCourt;
    return [
      for (final side in onCourt)
        for (final unit in side.units)
          HostLiveScoreSide(
            id: unit.id,
            label: unit.label,
            units: [unit],
            courtIndex: side.courtIndex,
          ),
    ];
  }

  /// What a row holds: its points, its place, or 1 once it finished. Places
  /// start in the order the rows are listed.
  int valueFor(Map<String, int> entered, String sideId) =>
      entered[sideId] ??
      (outcome == EventSuccessUnitOutcome.rank
          ? sides.indexWhere((side) => side.id == sideId) + 1
          : 0);

  /// What is entered once a row holds [value]. A place moves whoever held it
  /// to the place this row leaves, so every place is always taken once.
  Map<String, int> enter(Map<String, int> entered, String sideId, int value) {
    if (outcome != EventSuccessUnitOutcome.rank) {
      return {...entered, sideId: value};
    }
    final places = {
      for (final side in sides) side.id: valueFor(entered, side.id),
    };
    final leaving = places[sideId]!;
    return {
      for (final MapEntry(:key, value: place) in places.entries)
        key: key == sideId
            ? value
            : place == value
            ? leaving
            : place,
    };
  }

  /// The board if the host saves [entered] now, first place first.
  List<EventSuccessStandingEntry> preview(Map<String, int> entered) {
    final now = <String, int>{
      for (final side in sides)
        for (final unit in side.units) unit.id: valueFor(entered, side.id),
    };
    final ranked = outcome == EventSuccessUnitOutcome.rank;
    final rows =
        [
          for (final unit in units)
            if (!ranked || now.containsKey(unit.id))
              (
                unit: unit,
                value: ranked
                    ? now[unit.id]!
                    : unit.total + (now[unit.id] ?? 0),
              ),
        ]..sort((a, b) {
          final byValue = ranked
              ? a.value.compareTo(b.value)
              : b.value.compareTo(a.value);
          return byValue != 0 ? byValue : a.unit.label.compareTo(b.unit.label);
        });
    return [
      for (final (index, row) in rows.indexed)
        EventSuccessStandingEntry(
          unitId: row.unit.id,
          unitLabel: row.unit.label,
          position: index + 1,
          value: row.value,
          roundsRecorded: roundIndex + 1,
        ),
    ];
  }

  /// The round to save from what is [entered] by side id. Someone sitting
  /// out has no entry, so the round does not count as one they played.
  List<EventSuccessUnitOutcomeEntryInput> outcomes(Map<String, int> entered) =>
      [
        for (final side in sides)
          for (final unit in side.units)
            _outcomeFor(unit, valueFor(entered, side.id)),
      ];

  EventSuccessUnitOutcomeEntryInput _outcomeFor(
    EventSuccessOutcomeUnit unit,
    int value,
  ) => switch (outcome) {
    EventSuccessUnitOutcome.score => EventSuccessScoreOutcomeInput(
      unitId: unit.id,
      unitLabel: unit.label,
      score: value,
    ),
    EventSuccessUnitOutcome.rank => EventSuccessRankOutcomeInput(
      unitId: unit.id,
      unitLabel: unit.label,
      rank: value,
    ),
    EventSuccessUnitOutcome.completion => EventSuccessCompletionOutcomeInput(
      unitId: unit.id,
      unitLabel: unit.label,
      completed: value == 1,
    ),
    EventSuccessUnitOutcome.none => throw StateError(
      'This event records no results.',
    ),
  };
}
