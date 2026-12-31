/// Where the event's team has put someone who asked to join, before anyone
/// answers them. Only the team sees it.
enum EventRequestPile { letIn, maybe, notNow }

/// What became of moving one request between piles: it was saved, someone had
/// answered it already, or the guest is gone from the list.
enum EventRequestSortOutcome { saved, decided, unavailable }

/// What became of one request when its pile was sent. Everyone but [sent] is
/// still where they were.
enum EventRequestAnswerOutcome {
  sent,

  /// Someone on the team had answered it already.
  answered,

  /// It left the pile meanwhile.
  moved,

  /// The guest withdrew it.
  unavailable,

  /// The event has no place left for them.
  full,

  /// The event's booking rules keep them out.
  notAllowed,

  /// It did not go through, and can be sent again.
  failed,
}
