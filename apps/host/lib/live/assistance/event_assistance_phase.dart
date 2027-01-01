/// Where one decision about a guest or a group stands, live and in practice.
enum EventAssistancePhase {
  /// The host is choosing.
  ready,

  /// The choice is on its way.
  submitting,

  /// No answer came, so the same choice has to be sent again before another.
  retryRequired,

  /// What the host looked at has changed, so it has to be read again.
  refreshRequired,
  saved;

  /// [ready] holds only while what the host looks at is the latest.
  EventAssistancePhase whenCurrent(bool current) =>
      this == ready && !current ? refreshRequired : this;
}
