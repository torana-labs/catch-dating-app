/// A match score this device has not got to the server.
class EventContestUnsent {
  const EventContestUnsent({
    required this.id,
    required this.contestId,
    required this.scores,
    this.refused = false,
  });

  final String id;
  final String contestId;
  final List<int> scores;

  /// The server would not take it, so it has to be entered again. Otherwise
  /// it sends by itself once there is a connection.
  final bool refused;
}
