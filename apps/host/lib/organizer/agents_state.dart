import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:flutter/foundation.dart';

/// How the member's last answer to an agent's request ended.
enum OrganizerAgentAnswerKind {
  approved,
  declined,
  changed,
  gone,

  /// The server said why not, in its own words.
  refused,

  /// No answer came back; trying again is safe.
  unconfirmed,
}

/// The last answer's outcome, with the server's words when it gave some.
@immutable
class OrganizerAgentAnswer {
  const OrganizerAgentAnswer(
    this.kind, {
    this.headline = '',
    this.lines = const [],
  });

  final OrganizerAgentAnswerKind kind;
  final String headline;
  final List<String> lines;
}

/// What the member's agents ask them to approve, the one being answered and
/// how the last answer ended.
@immutable
class OrganizerAgentApprovalsState {
  const OrganizerAgentApprovalsState({
    this.approvals = const [],
    this.failed = false,
    this.answering,
    this.answer,
  });

  final List<AgentApproval> approvals;

  /// The requests could not be read, so none showing doesn't mean none wait.
  final bool failed;

  /// The request being answered, and how. One is answered at a time.
  final ({String id, AgentApprovalDecision decision})? answering;
  final OrganizerAgentAnswer? answer;
}

/// Connected agents as plain values: the organizer's agents, the time they
/// are read against, the one being disconnected and what waits for the
/// member's approval.
@immutable
class OrganizerAgentsState {
  const OrganizerAgentsState({
    required this.agents,
    required this.now,
    this.disconnectingId,
    this.approvals = const OrganizerAgentApprovalsState(),
  });

  final List<AgentConnection> agents;
  final DateTime now;

  /// The connection being ended; null when none is. One ends at a time.
  final String? disconnectingId;
  final OrganizerAgentApprovalsState approvals;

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
