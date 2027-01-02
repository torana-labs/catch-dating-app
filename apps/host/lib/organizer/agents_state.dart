import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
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
    this.unopened,
  });

  final List<AgentApproval> approvals;

  /// The requests could not be read, so none showing doesn't mean none wait.
  final bool failed;

  /// The request being answered, and how. One is answered at a time.
  final ({String id, AgentApprovalDecision decision})? answering;
  final OrganizerAgentAnswer? answer;

  /// The event whose plan did not open on the website.
  final String? unopened;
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
    this.stillConnected,
    this.copyFailure,
    this.approvals = const OrganizerAgentApprovalsState(),
    this.limits,
  });

  final List<AgentConnection> agents;
  final DateTime now;

  /// The connection being ended; null when none is. One ends at a time.
  final String? disconnectingId;

  /// The agent that could not be disconnected, and why.
  final ({String id, Object error})? stillConnected;

  /// Why the address could not be copied.
  final Object? copyFailure;
  final OrganizerAgentApprovalsState approvals;

  /// What the owner set for agents; null when it could not be read.
  final OrganizerAgentLimits? limits;

  bool get disconnecting => disconnectingId != null;
}

/// What the owner lets agents do, as [uid] sees it on Connected agents.
@immutable
class OrganizerAgentLimits {
  const OrganizerAgentLimits({
    required this.organizer,
    required this.access,
    required this.uid,
  });

  final Organizer organizer;
  final OrganizerAccess access;

  /// Who is looking.
  final String uid;

  bool get isOwner => organizer.isOwnedBy(uid);

  String get ownerName => organizerOwnerName(organizer);

  /// The owner's limit on the looker's own agents. The owner has none.
  AgentLimit get mine =>
      isOwner ? AgentLimit.same : AgentLimit.of(access.agentLimit(uid));

  /// The host who connected [agent], when the owner can change what it does.
  OrganizerHostProfile? hostToChange(AgentConnection agent) =>
      !isOwner || agent.memberUid == null
      ? null
      : organizer.displayHostProfiles
            .where(
              (host) =>
                  host.uid == agent.memberUid &&
                  !organizer.isOwnedBy(host.uid) &&
                  organizer.isHostedBy(host.uid),
            )
            .firstOrNull;

  /// The owner switched off the agents of the host who connected [agent].
  bool isOff(AgentConnection agent) =>
      switch (agent.mine ? uid : agent.memberUid) {
        final member? when !organizer.isOwnedBy(member) =>
          AgentLimit.of(access.agentLimit(member)) == AgentLimit.off,
        _ => false,
      };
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
