import 'package:catch_host_app/organizer/agent_approvals_section.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// What the member's agents ask them to approve, then the organizer's
/// connected agents, a row each: its name, who connected it and when, when it
/// was last active, what it can do, then See activity and Disconnect. With
/// none, the address an agent connects to and a way to copy it.
class OrganizerAgentsBody extends StatelessWidget {
  const OrganizerAgentsBody({
    super.key,
    required this.state,
    required this.address,
    required this.onDecide,
    required this.onRetryApprovals,
    required this.onActivity,
    required this.onDisconnect,
    required this.onCopyAddress,
  });

  final OrganizerAgentsState state;

  /// What a person adds to their agent as a custom connector.
  final String address;
  final void Function(AgentApproval, AgentApprovalDecision) onDecide;
  final VoidCallback onRetryApprovals;
  final ValueChanged<AgentConnection> onActivity;
  final ValueChanged<AgentConnection> onDisconnect;
  final VoidCallback onCopyAddress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final approvals = organizerAgentApprovals(
      context,
      state: state.approvals,
      onDecide: onDecide,
      onRetry: onRetryApprovals,
    );
    if (state.agents.isEmpty) {
      return CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
          ...approvals,
          CatchEmptyState(
            title: l10n.hostOrganizerAgentsEmptyTitle,
            message: l10n.hostOrganizerAgentsEmptyBody,
          ),
          CatchSurface(
            child: CatchStack(
              align: CatchStackAlign.start,
              children: [
                CatchText(address, variant: CatchTextVariant.titleRow),
                CatchButton(
                  key: const ValueKey<String>('organizer-agents-copy'),
                  label: l10n.hostOrganizerAgentsCopyAddress,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  leading: CatchIcon(CatchIcons.copy),
                  onPressed: onCopyAddress,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        ...approvals,
        CatchSection(
          children: [
            for (final agent in state.agents)
              CatchIndexRow(
                key: ValueKey<String>('organizer-agent-${agent.id}'),
                title: organizerAgentName(l10n, agent.agentName),
                titleMaxLines: 2,
                density: CatchIndexRowSize.regular,
                onTap: null,
                end: const CatchRowEnd.none(),
                footer: CatchStack(
                  align: CatchStackAlign.start,
                  children: [
                    CatchStack(
                      gap: CatchStackGap.g4,
                      align: CatchStackAlign.start,
                      children: [
                        for (final fact in _facts(context, agent))
                          CatchText(
                            fact,
                            variant: CatchTextVariant.bodyMeta,
                            tone: CatchTextTone.secondary,
                          ),
                      ],
                    ),
                    CatchStack(
                      direction: CatchStackDirection.row,
                      gap: CatchStackGap.g8,
                      wrap: true,
                      children: [
                        CatchButton(
                          key: ValueKey<String>(
                            'organizer-agent-activity-${agent.id}',
                          ),
                          label: l10n.hostOrganizerAgentsSeeActivity,
                          semanticsLabel: l10n
                              .hostOrganizerAgentsSeeActivityLabel(
                                agent: organizerAgentName(
                                  l10n,
                                  agent.agentName,
                                ),
                              ),
                          variant: CatchButtonVariant.secondary,
                          size: CatchButtonSize.sm,
                          onPressed: () => onActivity(agent),
                        ),
                        CatchButton(
                          key: ValueKey<String>(
                            'organizer-agent-disconnect-${agent.id}',
                          ),
                          label: l10n.hostOrganizerAgentsDisconnect,
                          semanticsLabel: l10n
                              .hostOrganizerAgentsDisconnectLabel(
                                agent: organizerAgentName(
                                  l10n,
                                  agent.agentName,
                                ),
                              ),
                          variant: CatchButtonVariant.secondary,
                          size: CatchButtonSize.sm,
                          status: state.disconnectingId == agent.id
                              ? CatchButtonStatus.loading
                              : CatchButtonStatus.idle,
                          onPressed: state.disconnecting
                              ? null
                              : () => onDisconnect(agent),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Who connected [agent] and when, when it was last active, and what it can
  /// do.
  List<String> _facts(BuildContext context, AgentConnection agent) {
    final l10n = context.l10n;
    final day = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final connected = day.format(agent.connectedAt.toLocal());
    final activity = organizerAgentActivity(agent.lastActiveAt, state.now);
    return [
      if (agent.mine)
        l10n.hostOrganizerAgentsConnectedByYou(date: connected)
      else if (agent.memberName case final member?)
        l10n.hostOrganizerAgentsConnectedByMember(name: member, date: connected)
      else
        l10n.hostOrganizerAgentsConnectedByFormerMember(date: connected),
      switch (activity.activity) {
        OrganizerAgentActivity.pastHour =>
          l10n.hostOrganizerAgentsActivePastHour,
        OrganizerAgentActivity.hours => l10n.hostOrganizerAgentsActiveHours(
          hours: activity.count,
        ),
        OrganizerAgentActivity.days => l10n.hostOrganizerAgentsActiveDays(
          days: activity.count,
        ),
        OrganizerAgentActivity.date => l10n.hostOrganizerAgentsActiveOn(
          date: day.format(agent.lastActiveAt.toLocal()),
        ),
      },
      if (agent.scopeTitles.isNotEmpty) agent.scopeTitles.join(' · '),
    ];
  }
}

/// The [name] an agent gave itself, or "Unnamed agent".
String organizerAgentName(AppLocalizations l10n, String? name) =>
    name ?? l10n.hostOrganizerAgentsUnnamed;
