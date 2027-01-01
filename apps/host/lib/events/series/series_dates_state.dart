import 'package:catch_events/domain/event_series_publication.dart';
import 'package:flutter/foundation.dart';

/// Publishing dates of a weekly series: how far it is, or how it went.
@immutable
class HostSeriesDatesState {
  const HostSeriesDatesState({
    this.sending = false,
    this.outcomes = const <String, EventSeriesDateOutcome>{},
  });

  final bool sending;

  /// Each date's outcome, by event, as far as it is known.
  final Map<String, EventSeriesDateOutcome> outcomes;

  bool get done => !sending && outcomes.isNotEmpty;

  int get published =>
      outcomes.values.where((outcome) => outcome.isPublished).length;

  /// The dates that can be sent again as they are.
  List<String> get failed => [
    for (final MapEntry(:key, :value) in outcomes.entries)
      if (value == EventSeriesDateOutcome.failed) key,
  ];
}
