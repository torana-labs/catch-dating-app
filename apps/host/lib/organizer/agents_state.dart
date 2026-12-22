import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:flutter/foundation.dart';

/// Connected agents as plain values: the organizer's agents, the time they
/// are read against, and the one being disconnected.
@immutable
class OrganizerAgentsState {
  const OrganizerAgentsState({
    required this.agents,
    required this.now,
    this.disconnectingId,
  });

  final List<AgentConnection> agents;
  final DateTime now;

  /// The connection being ended; null when none is. One ends at a time.
  final String? disconnectingId;

  bool get disconnecting => disconnectingId != null;
}

/// How long ago an agent was active, no finer than the server knows it.
enum OrganizerAgentActivity { pastHour, hours, days, date }

/// [at] against [now]: the past hour, whole hours within a day, whole days
/// within a week, else its date. A time ahead of this phone's clock is the
/// past hour.
({OrganizerAgentActivity activity, int count}) organizerAgentActivity(
  DateTime at,
  DateTime now,
) {
  final age = now.difference(at);
  if (age.inHours < 1) {
    return (activity: OrganizerAgentActivity.pastHour, count: 0);
  }
  if (age.inDays < 1) {
    return (activity: OrganizerAgentActivity.hours, count: age.inHours);
  }
  if (age.inDays < 7) {
    return (activity: OrganizerAgentActivity.days, count: age.inDays);
  }
  return (activity: OrganizerAgentActivity.date, count: 0);
}
