// What a host can do: the invite, one host's switches, and the limit on
// their agents.

import 'package:catch_host_app/organizer/team/host_agents_screen.dart';
import 'package:catch_host_app/organizer/team/invite_screen.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

const _can = {
  HostOperationsFixtures.coHostUid: [
    'events',
    'door',
    'page',
    'guests',
    'messages',
  ],
};

List<Object> _with([
  OrganizerAccess access = const OrganizerAccess(hosts: _can),
]) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
  ),
  ...organizerCaptureOverrides(access: access),
  agentConnectionsProvider(organizerCaptureOrganizer.id).overrideWithValue(
    AsyncData([
      AgentConnection(
        id: 'co-host',
        agentName: 'Example Planner',
        memberName: 'Rishi Mehta',
        memberUid: HostOperationsFixtures.coHostUid,
        mine: false,
        scopeTitles: const ['See your events'],
        connectedAt: DateTime(2026, 12, 12),
        lastActiveAt: DateTime(2026, 12, 20),
      ),
    ]),
  ),
];

Widget _agents() => OrganizerHostAgentsScreen(
  organizerId: organizerCaptureOrganizer.id,
  hostId: HostOperationsFixtures.coHostUid,
);

final hostOrganizerTeamAccessCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_invite',
    routeIds: const <String>['hostOrganizerInviteScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(),
    builder: (context) =>
        OrganizerInviteScreen(organizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(),
    builder: (context) => organizerHostAccessCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_access_check',
    routeIds: const <String>['hostOrganizerHostAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(const OrganizerAccess()),
    builder: (context) => organizerHostAccessCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(),
    builder: (context) => _agents(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_host_agents_limited',
    routeIds: const <String>['hostOrganizerHostAgentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      const OrganizerAccess(
        hosts: _can,
        agentLimits: {
          HostOperationsFixtures.coHostUid: ['events', 'door'],
        },
      ),
    ),
    builder: (context) => _agents(),
  ),
];
