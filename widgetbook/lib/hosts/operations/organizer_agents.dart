import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/Organizer/Connected agents';

final _now = DateTime(2026, 12, 22, 15);

final _agents = [
  AgentConnection(
    id: 'connection-mine',
    agentName: 'Example Agent',
    memberName: 'Meher',
    mine: true,
    scopeTitles: const ['See your events', 'Create private drafts'],
    connectedAt: DateTime(2026, 12, 12),
    lastActiveAt: DateTime(2026, 12, 22, 14, 40),
  ),
  AgentConnection(
    id: 'connection-teammate',
    agentName: 'Example Planner for Busy Weekends',
    memberName: 'Dev Patel',
    mine: false,
    scopeTitles: const ['See your events'],
    connectedAt: DateTime(2026, 11, 30),
    lastActiveAt: DateTime(2026, 12, 19, 9),
  ),
  AgentConnection(
    id: 'connection-former',
    agentName: 'Example Notes',
    memberName: null,
    mine: false,
    scopeTitles: const ['See your events'],
    connectedAt: DateTime(2026, 9, 4),
    lastActiveAt: DateTime(2026, 10, 2),
  ),
];

Widget _body(OrganizerAgentsState state) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(
    child: CatchScreen(
      body: OrganizerAgentsBody(
        state: state,
        address: Brand.webUri('/mcp').toString(),
        onDisconnect: (_) {},
        onCopyAddress: () {},
      ),
    ),
  ),
);

@widgetbook.UseCase(name: 'Agents', type: OrganizerAgentsBody, path: _path)
Widget organizerAgentsList(BuildContext context) =>
    _body(OrganizerAgentsState(agents: _agents, now: _now));

@widgetbook.UseCase(
  name: 'Disconnecting',
  type: OrganizerAgentsBody,
  path: _path,
)
Widget organizerAgentsDisconnecting(BuildContext context) => _body(
  OrganizerAgentsState(
    agents: _agents,
    now: _now,
    disconnectingId: 'connection-mine',
  ),
);

@widgetbook.UseCase(
  name: 'No agents connected',
  type: OrganizerAgentsBody,
  path: _path,
)
Widget organizerAgentsEmpty(BuildContext context) =>
    _body(OrganizerAgentsState(agents: const [], now: _now));
