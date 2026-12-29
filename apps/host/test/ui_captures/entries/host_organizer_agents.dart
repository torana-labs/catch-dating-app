// Connected agents: a request waiting for approval above the agents, the
// empty screen with the address to add, and what one agent did.

import 'package:catch_host_app/organizer/agent_activity_screen.dart';
import 'package:catch_host_app/organizer/agents_screen.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

final _now = DateTime(2026, 12, 22, 16);

List<Object> _with(_Agents agents) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
    agentApprovals: agents.waiting,
  ),
  watchOrganizerAccessProvider(
    organizerCaptureOrganizer.id,
  ).overrideWithValue(const AsyncData(OrganizerAccess())),
  agentConnectionsRepositoryProvider.overrideWithValue(agents),
];

final hostOrganizerAgentCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_organizer_agents',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      _Agents(
        connected: [
          _agent('mine', 'Example Agent', mine: true),
          _agent('other', 'Second Example Agent', mine: false),
        ],
        waiting: [
          AgentApproval(
            id: 'ap_capture',
            organizerId: organizerCaptureOrganizer.id,
            agentName: 'Example Agent',
            headline: 'Update to 38 guests of Harbor Night Run',
            lines: const ['Doors open at 7 now. Meet at the lighthouse steps.'],
            previewHash: 'capture',
            askedAt: _now.subtract(const Duration(hours: 2)),
            approveBy: _now.add(const Duration(hours: 22)),
          ),
        ],
      ),
    ),
    builder: (context) =>
        OrganizerAgentsScreen(initialOrganizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agents_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(_Agents()),
    builder: (context) =>
        OrganizerAgentsScreen(initialOrganizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_agent_activity',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      _Agents(connected: [_agent('mine', 'Example Agent', mine: true)]),
    ),
    builder: (context) => OrganizerAgentActivityScreen(
      connectionId: 'mine',
      initialOrganizerId: organizerCaptureOrganizer.id,
    ),
  ),
];

AgentConnection _agent(String id, String name, {required bool mine}) =>
    AgentConnection(
      id: id,
      agentName: name,
      memberName: mine ? 'Meher' : 'Dev Patel',
      mine: mine,
      scopeTitles: const ['See your events', 'See your people'],
      connectedAt: DateTime(2026, 12, 12),
      lastActiveAt: _now.subtract(const Duration(minutes: 20)),
    );

class _Agents extends Fake implements AgentConnectionsRepository {
  _Agents({this.connected = const [], this.waiting = const []});

  final List<AgentConnection> connected;
  final List<AgentApproval> waiting;

  @override
  Future<List<AgentConnection>> list(String organizerId) async => connected;

  @override
  Future<AgentActivityLog> activity({
    required String organizerId,
    required String connectionId,
    String? cursor,
  }) async => AgentActivityLog(
    entries: [
      for (final (index, (action, outcome, people)) in const [
        ('message.event-update', AgentActivityOutcome.asked, 38),
        ('attendance.get', AgentActivityOutcome.done, 38),
        ('people.search', AgentActivityOutcome.done, 24),
        ('people.export', AgentActivityOutcome.done, 412),
        ('event.draft', AgentActivityOutcome.saved, 0),
        ('money.summary', AgentActivityOutcome.refused, 0),
      ].indexed)
        AgentActivityEntry(
          id: '$index',
          action: action,
          outcome: outcome,
          people: people,
          at: _now.subtract(Duration(hours: index * 5)),
        ),
    ],
    peopleToday: 62,
    filesToday: 1,
    nextCursor: 'older',
  );
}
