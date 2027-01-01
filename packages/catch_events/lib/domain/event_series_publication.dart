/// What became of one date of a weekly series that the host published.
enum EventSeriesDateOutcome {
  published,
  alreadyPublished,

  /// It has started.
  past,

  /// The organizer has another event then.
  overlaps,

  /// Tickets are sold elsewhere and this date has no link of its own.
  needsTicketLink,

  /// Something it needs is in neither the date nor the series.
  needsDetails,

  /// It was cancelled, or is no longer part of the series.
  unavailable,

  /// It did not go through, and can be sent again.
  failed;

  bool get isPublished => this == published || this == alreadyPublished;

  /// An outcome this build does not know reads as [failed].
  static EventSeriesDateOutcome of(String wire) => values.firstWhere(
    (value) => value.name == wire,
    orElse: () => EventSeriesDateOutcome.failed,
  );
}

/// Each date's outcome from a `publishEventSeries` response, by event.
Map<String, EventSeriesDateOutcome> eventSeriesDateOutcomes(Object? raw) {
  final events = raw is Map ? raw['events'] : null;
  if (events is! List) {
    throw const FormatException('Invalid series publication result');
  }
  final outcomes = <String, EventSeriesDateOutcome>{};
  for (final event in events) {
    if (event case {
      'eventId': final String id,
      'outcome': final String outcome,
    }) {
      outcomes[id] = EventSeriesDateOutcome.of(outcome);
    } else {
      throw const FormatException('Invalid series publication result');
    }
  }
  return outcomes;
}
