import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The organizer's connected agents, a card each: its name, who connected it
/// and when, when it was last active, what it can do, then Disconnect. With
/// none, the address an agent connects to and a way to copy it.
class OrganizerAgentsBody extends StatelessWidget {
  const OrganizerAgentsBody({
    super.key,
    required this.state,
    required this.address,
    required this.onDisconnect,
    required this.onCopyAddress,
  });

  final OrganizerAgentsState state;

  /// What a person adds to their agent as a custom connector.
  final String address;
  final ValueChanged<AgentConnection> onDisconnect;
  final VoidCallback onCopyAddress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.agents.isEmpty) {
      return CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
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
        for (final agent in state.agents)
          _AgentCard(
            key: ValueKey<String>('organizer-agent-${agent.id}'),
            agent: agent,
            now: state.now,
            disconnecting: state.disconnectingId == agent.id,
            onDisconnect: state.disconnecting
                ? null
                : () => onDisconnect(agent),
          ),
      ],
    );
  }
}

class _AgentCard extends StatelessWidget {
  const _AgentCard({
    super.key,
    required this.agent,
    required this.now,
    required this.disconnecting,
    required this.onDisconnect,
  });

  final AgentConnection agent;
  final DateTime now;
  final bool disconnecting;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = organizerAgentName(l10n, agent);
    final day = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final connected = day.format(agent.connectedAt.toLocal());
    final activity = organizerAgentActivity(agent.lastActiveAt, now);
    final facts = [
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
      if (agent.scopeTitles.isNotEmpty) agent.scopeTitles.join(', '),
    ];
    return CatchSurface(
      child: CatchStack(
        align: CatchStackAlign.start,
        children: [
          CatchStack(
            gap: CatchStackGap.g4,
            align: CatchStackAlign.start,
            children: [
              CatchText(name, variant: CatchTextVariant.titleRow),
              for (final fact in facts)
                CatchText(
                  fact,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
          CatchButton(
            label: l10n.hostOrganizerAgentsDisconnect,
            semanticsLabel: l10n.hostOrganizerAgentsDisconnectLabel(
              agent: name,
            ),
            variant: CatchButtonVariant.secondary,
            size: CatchButtonSize.sm,
            status: disconnecting
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: onDisconnect,
          ),
        ],
      ),
    );
  }
}

/// The agent's own name, or "Unnamed agent".
String organizerAgentName(AppLocalizations l10n, AgentConnection agent) =>
    agent.agentName ?? l10n.hostOrganizerAgentsUnnamed;
