import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_fixtures.dart';
import '../../support/organizer/organizer_team_harness.dart';

const _runsEvents = ['events', 'door', 'page', 'guests', 'messages'];

AgentConnection _agent(String id, String? memberUid) => AgentConnection(
  id: id,
  agentName: 'Agent $id',
  memberName: 'Dev Patel',
  memberUid: memberUid,
  mine: false,
  scopeTitles: const [],
  connectedAt: DateTime(2026, 12, 12),
  lastActiveAt: teamNow.subtract(const Duration(hours: 2)),
);

OrganizerAccess _access({
  List<String> can = _runsEvents,
  List<String>? limit,
}) => OrganizerAccess(
  hosts: {organizerHostUid: can},
  agentLimits: {organizerHostUid: ?limit},
);

final _save = teamKey('organizer-agents-save');

void main() {
  testWidgets('limiting agents chooses from what the host can do', (
    tester,
  ) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(),
    );
    await tapTeam(tester, 'Limited');
    // Money is not the host's to pass on, and no agent edits the page.
    expect(find.text('See sales'), findsNothing);
    expect(find.text('Edit your page'), findsNothing);
    await tapTeam(tester, 'Create and edit events');
    await tapTeam(tester, _save);

    final change = repository.permissionChanges.single;
    expect(change.permissions.names, _runsEvents);
    expect(change.agentPermissions, {OrganizerPermission.events});
    expect(find.text('What Dev can do'), findsOneWidget);
  });

  testWidgets('off stores an empty limit, and same lifts it', (tester) async {
    final off = await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(),
    );
    await tapTeam(tester, 'Off');
    await tapTeam(tester, _save);
    expect(off.permissionChanges.single.agentPermissions, isEmpty);
  });

  testWidgets('same as the host lifts the limit', (tester) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(limit: []),
    );
    await tapTeam(tester, 'Same as Dev');
    await tapTeam(tester, _save);
    expect(repository.permissionChanges.single.agentPermissions, isNull);
  });

  testWidgets('with nothing on for the host there is nothing to limit', (
    tester,
  ) async {
    await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(can: []),
    );
    expect(find.text('Limited'), findsNothing);
    expect(
      find.textContaining('Nothing is turned on for Dev yet'),
      findsOneWidget,
    );
  });

  testWidgets('lists only the agents this host connected', (tester) async {
    await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(),
      agents: TeamAgents([
        _agent('theirs', organizerHostUid),
        _agent('other', organizerOwnerUid),
      ]),
    );
    expect(find.text('Agent theirs'), findsOneWidget);
    expect(find.text('Last active 2 hours ago'), findsOneWidget);
    expect(find.text('Agent other'), findsNothing);
    await tapTeam(tester, 'Agent theirs');
    expect(find.textContaining('agentId=theirs'), findsOneWidget);
  });

  testWidgets('claims nothing when the server names no one', (tester) async {
    await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(),
      agents: TeamAgents([_agent('unknown', null)]),
    );
    expect(find.text('Connected by Dev'), findsNothing);
    expect(find.textContaining('hasn’t connected an agent'), findsNothing);
  });

  testWidgets('a list that fails to load does not stop the limit', (
    tester,
  ) async {
    final agents = TeamAgents(const [])..error = StateError('offline');
    await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(),
      agents: agents,
    );
    expect(find.text('We couldn’t load these agents'), findsOneWidget);
    expect(find.text('No agents connected'), findsNothing);
    expect(find.text('Same as Dev'), findsOneWidget);

    agents
      ..error = null
      ..agents = [_agent('one', organizerHostUid)];
    await tapTeam(tester, 'Try again');
    expect(find.text('We couldn’t load these agents'), findsNothing);
    expect(find.text('Agent one'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await pumpOrganizerTeam(
      tester,
      at: teamHostAgentsPath,
      access: _access(limit: ['events']),
      size: const Size(320, 5000),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
