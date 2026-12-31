import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:flutter/foundation.dart';

/// One host's agents as the owner is setting them: how much of the host's
/// access they get and, when limited, which parts.
@immutable
class HostAgentsState {
  const HostAgentsState({
    required this.can,
    required this.limit,
    this.on = const {},
  });

  /// The stored limit, against what the host [can] do now.
  factory HostAgentsState.stored({
    required Set<OrganizerPermission> can,
    required Set<OrganizerPermission>? limit,
  }) => HostAgentsState(
    can: can,
    limit: AgentLimit.of(limit),
    on: {...?limit}.intersection(offered(can)),
  );

  /// What the host can do.
  final Set<OrganizerPermission> can;
  final AgentLimit limit;

  /// What a limited agent may do.
  final Set<OrganizerPermission> on;

  /// The parts of [can] an agent has any use for. None edits the page.
  static Set<OrganizerPermission> offered(Set<OrganizerPermission> can) =>
      can.difference(const {OrganizerPermission.page});

  /// Limited is offered only when there is something to choose from.
  List<AgentLimit> get choices => [
    AgentLimit.same,
    if (offered(can).isNotEmpty || limit == AgentLimit.limited)
      AgentLimit.limited,
    AgentLimit.off,
  ];

  /// What saving this stores: null for no limit, empty for off.
  Set<OrganizerPermission>? get toSave => switch (limit) {
    AgentLimit.same => null,
    AgentLimit.limited => on,
    AgentLimit.off => const {},
  };

  HostAgentsState choose(AgentLimit limit) =>
      HostAgentsState(can: can, limit: limit, on: on);

  HostAgentsState turnOn(Set<OrganizerPermission> on) =>
      HostAgentsState(can: can, limit: limit, on: on);

  @override
  bool operator ==(Object other) =>
      other is HostAgentsState &&
      other.limit == limit &&
      setEquals(other.can, can) &&
      (limit != AgentLimit.limited || setEquals(other.on, on));

  @override
  int get hashCode => limit.hashCode;
}
