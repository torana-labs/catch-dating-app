import 'package:catch_platform/cache/cache_tags.dart';

/// Organizer reads a write can make stale.
abstract final class OrganizerTags {
  /// One event's door team: the staff grants that granting or revoking
  /// access changes.
  static CacheTag eventStaff(String eventId) => _EventStaffTag(eventId);

  /// The outside AI agents connected to one organizer, which disconnecting
  /// one changes.
  static CacheTag connectedAgents(String organizerId) =>
      _ConnectedAgentsTag(organizerId);

  /// What the signed-in member's agents asked them to approve, which each
  /// answer changes, and disconnecting an agent.
  static const CacheTag agentApprovals = _AgentApprovalsTag();
}

final class _EventStaffTag extends CacheTag {
  const _EventStaffTag(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class _ConnectedAgentsTag extends CacheTag {
  const _ConnectedAgentsTag(this.organizerId);

  final String organizerId;

  @override
  List<Object?> get props => [organizerId];
}

final class _AgentApprovalsTag extends CacheTag {
  const _AgentApprovalsTag();

  @override
  List<Object?> get props => const [];
}
