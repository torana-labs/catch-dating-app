import 'package:catch_live/domain/event_success_standings.dart';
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

  final HostLiveScoresStatus status;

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

  /// The rows the host types points into.
  List<HostLiveScoreSide> get sides =>
      courtSides ??
      [
        for (final unit in units)
          HostLiveScoreSide(
            id: unit.id,
            label: unit.label,
            units: [EventSuccessOutcomeUnit(id: unit.id, label: unit.label)],
            total: unit.total,
          ),
      ];

  /// The round to save from the [points] typed by side id. Someone sitting
  /// out has no entry, so the round does not count as one they played.
  List<EventSuccessScoreOutcomeInput> outcomes(Map<String, int> points) => [
    for (final side in sides)
      for (final unit in side.units)
        EventSuccessScoreOutcomeInput(
          unitId: unit.id,
          unitLabel: unit.label,
          score: points[side.id] ?? 0,
        ),
  ];
}
