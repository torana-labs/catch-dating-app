import 'package:catch_host_app/organizer/agent_activity_body.dart';
import 'package:catch_host_app/organizer/agent_approvals_section.dart';
import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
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

AgentApproval _approval({bool started = false, String? eventId}) =>
    AgentApproval(
      id: 'approval-update',
      organizerId: 'organizer-example',
      agentName: 'Example Agent',
      headline: eventId == null
          ? 'Update to 38 guests of Harbor Night Run'
          : 'Publish Harbor Lane Doubles',
      lines: [
        if (eventId == null)
          'We start at 7:15 pm instead of 7:00 pm. Meet at the pier steps.'
        else
          'Pools of 4, then a knockout. 32 places.',
      ],
      previewHash: 'preview-example',
      askedAt: DateTime(2026, 12, 22, 14, 30),
      approveBy: DateTime(2026, 12, 23, 14, 30),
      started: started,
      eventId: eventId,
    );

Widget _screen(Widget body) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(child: CatchScreen(body: body)),
);

Widget _body(OrganizerAgentsState state) => _screen(
  OrganizerAgentsBody(
    data: CatchData.ready(state),
    address: Brand.webUri('/mcp').toString(),
    onDecide: (_, _) {},
    onReviewPlan: (_) {},
    onRetryApprovals: () {},
    onActivity: (_) {},
    onDisconnect: (_) {},
    onChangeAccess: (_) {},
    onCopyAddress: () {},
  ),
);

Widget _card({
  bool started = false,
  String? eventId,
  AgentApprovalDecision? answering,
}) => _screen(
  CatchPageBody.sections([
    OrganizerAgentApprovalCard(
      approval: _approval(started: started, eventId: eventId),
      answering: answering,
      onDecide: answering == null ? (_) {} : null,
      onReviewPlan: (_) {},
    ),
  ]),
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

@widgetbook.UseCase(
  name: 'Waiting for approval',
  type: OrganizerAgentsBody,
  path: _path,
)
Widget organizerAgentsWaiting(BuildContext context) => _body(
  OrganizerAgentsState(
    agents: _agents,
    now: _now,
    approvals: OrganizerAgentApprovalsState(approvals: [_approval()]),
  ),
);

@widgetbook.UseCase(
  name: 'Request changed before the answer',
  type: OrganizerAgentsBody,
  path: _path,
)
Widget organizerAgentsRequestChanged(BuildContext context) => _body(
  OrganizerAgentsState(
    agents: _agents,
    now: _now,
    approvals: OrganizerAgentApprovalsState(
      approvals: [_approval()],
      answer: const OrganizerAgentAnswer(OrganizerAgentAnswerKind.changed),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Waiting',
  type: OrganizerAgentApprovalCard,
  path: _path,
)
Widget organizerAgentApprovalWaiting(BuildContext context) => _card();

@widgetbook.UseCase(
  name: 'Approving',
  type: OrganizerAgentApprovalCard,
  path: _path,
)
Widget organizerAgentApprovalApproving(BuildContext context) =>
    _card(answering: AgentApprovalDecision.approve);

@widgetbook.UseCase(
  name: 'Started, can only be finished',
  type: OrganizerAgentApprovalCard,
  path: _path,
)
Widget organizerAgentApprovalStarted(BuildContext context) =>
    _card(started: true);

@widgetbook.UseCase(
  name: 'Last 30 days',
  type: OrganizerAgentActivityBody,
  path: _path,
)
Widget organizerAgentActivity(BuildContext context) => _screen(
  OrganizerAgentActivityBody(
    data: CatchData.ready(
      AgentActivityLog(
        entries: [
          AgentActivityEntry(
            id: 'activity-asked',
            action: 'message.event-update',
            outcome: AgentActivityOutcome.asked,
            people: 38,
            at: DateTime(2026, 12, 22, 14, 30),
          ),
          AgentActivityEntry(
            id: 'activity-read',
            action: 'people.search',
            outcome: AgentActivityOutcome.done,
            people: 12,
            at: DateTime(2026, 12, 22, 14, 20),
          ),
        ],
        peopleToday: 50,
        filesToday: 0,
        nextCursor: 'older',
      ),
    ),
    onMore: () {},
  ),
);

@widgetbook.UseCase(
  name: 'A whole plan, read on its page',
  type: OrganizerAgentApprovalCard,
  path: _path,
)
Widget organizerAgentApprovalPlan(BuildContext context) =>
    _card(eventId: 'event-example');
