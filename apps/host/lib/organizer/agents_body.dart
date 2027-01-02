import 'package:catch_host_app/organizer/agent_approvals_section.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the member's agents ask them to approve, then the organizer's
/// connected agents, a box each: its name, which opens what it did, with who
/// connected it and when, when it was last active and what it can do, then
/// Disconnect. Last, the address one more agent connects to, with Copy; with no
/// agent it is the whole page.
class OrganizerAgentsBody extends StatelessWidget {
  const OrganizerAgentsBody({
    super.key,
    required this.data,
    required this.address,
    required this.onDecide,
    required this.onReviewPlan,
    required this.onRetryApprovals,
    required this.onActivity,
    required this.onDisconnect,
    required this.onChangeAccess,
    required this.onCopyAddress,
  });

  final CatchData<OrganizerAgentsState> data;

  /// What a person adds to their agent as a custom connector.
  final String address;
  final void Function(AgentApproval, AgentApprovalDecision) onDecide;
  final ValueChanged<String> onReviewPlan;
  final VoidCallback onRetryApprovals;
  final ValueChanged<AgentConnection> onActivity;
  final ValueChanged<AgentConnection> onDisconnect;

  /// The owner opens what this host's agents can do.
  final ValueChanged<OrganizerHostProfile> onChangeAccess;
  final VoidCallback onCopyAddress;

  static final _sample = OrganizerAgentsState(
    now: DateTime(2026),
    agents: [
      for (var agent = 0; agent < 2; agent += 1)
        AgentConnection(
          id: 'sample-$agent',
          agentName: CatchSkeleton.sampleRecordTitle,
          memberName: CatchSkeleton.samplePersonName,
          mine: false,
          scopeTitles: const [CatchSkeleton.sampleDescriptionText],
          connectedAt: DateTime(2026),
          lastActiveAt: DateTime(2026),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<OrganizerAgentsState>(
      data: data,
      sample: _sample,
      sectionsBuilder: (state) {
        final limits = state.limits;
        final mine = limits?.mine ?? AgentLimit.same;
        final connect = CatchSection(
          title: state.agents.isEmpty
              ? null
              : l10n.hostOrganizerAgentsConnectAnother,
          note: state.agents.isEmpty ? null : l10n.hostOrganizerAgentsEmptyBody,
          children: [
            if (state.copyError case final words?)
              CatchNotice.inline(tone: CatchNoticeTone.danger, body: words),
            CatchFactRow(
              label: address,
              value: null,
              action: CatchRowEndAction(
                key: const ValueKey<String>('organizer-agents-copy'),
                label: l10n.hostOrganizerAgentsCopyAddress,
                onPressed: onCopyAddress,
              ),
            ),
          ],
        );
        return [
          ...organizerAgentApprovals(
            context,
            state: state.approvals,
            onDecide: onDecide,
            onReviewPlan: onReviewPlan,
            unopened: state.unopenedPlan,
            onRetry: onRetryApprovals,
          ),
          if (state.agents.isEmpty && limits != null && mine == AgentLimit.off)
            CatchEmptyState(
              icon: CatchIcons.locked,
              title: l10n.hostOrganizerAgentsOffEmptyTitle,
              message: l10n.hostOrganizerAgentsOffEmptyBody(
                owner: limits.ownerName,
              ),
            )
          else if (state.agents.isEmpty) ...[
            CatchEmptyState(
              title: l10n.hostOrganizerAgentsEmptyTitle,
              message: l10n.hostOrganizerAgentsEmptyBody,
            ),
            connect,
          ] else ...[
            if (limits != null && mine != AgentLimit.same)
              CatchNotice.inline(
                title: mine == AgentLimit.off
                    ? l10n.hostOrganizerAgentsOffTitle(owner: limits.ownerName)
                    : l10n.hostOrganizerAgentsLimitedTitle(
                        owner: limits.ownerName,
                      ),
                body: mine == AgentLimit.off
                    ? l10n.hostOrganizerAgentsOffBody
                    : l10n.hostOrganizerAgentsLimitedBody,
              ),
            for (final agent in state.agents)
              CatchSection(
                key: ValueKey<String>('organizer-agent-${agent.id}'),
                children: [
                  CatchLinkRow(
                    key: ValueKey<String>(
                      'organizer-agent-activity-${agent.id}',
                    ),
                    title: organizerAgentName(l10n, agent.agentName),
                    support: _facts(context, state, agent).join('\n'),
                    onTap: () => onActivity(agent),
                  ),
                  if (limits?.hostToChange(agent) case final host?)
                    CatchLinkRow(
                      key: ValueKey<String>(
                        'organizer-agent-access-${agent.id}',
                      ),
                      title: l10n.hostOrganizerAgentsChangeAccess,
                      semanticLabel: _spoken(
                        l10n,
                        l10n.hostOrganizerAgentsChangeAccess,
                        agent,
                      ),
                      onTap: () => onChangeAccess(host),
                    ),
                  if (state.disconnectErrors[agent.id] case final words?)
                    CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: words,
                    ),
                  CatchLinkRow(
                    key: ValueKey<String>(
                      'organizer-agent-disconnect-${agent.id}',
                    ),
                    title: l10n.hostOrganizerAgentsDisconnect,
                    semanticLabel: _spoken(
                      l10n,
                      l10n.hostOrganizerAgentsDisconnect,
                      agent,
                    ),
                    destructive: true,
                    busy: state.disconnecting.contains(agent.id),
                    onTap: () => onDisconnect(agent),
                  ),
                ],
              ),
            if (mine != AgentLimit.off) connect,
          ],
        ];
      },
    );
  }

  /// A row's words for a screen reader, which hears a row without the one over
  /// it: the agent's name follows the [action].
  String _spoken(AppLocalizations l10n, String action, AgentConnection agent) =>
      '$action, ${organizerAgentName(l10n, agent.agentName)}';

  /// Who connected [agent] and when, when it was last active, and what it can
  /// do.
  List<String> _facts(
    BuildContext context,
    OrganizerAgentsState state,
    AgentConnection agent,
  ) {
    final l10n = context.l10n;
    final connected = AppTimeFormatters.monthDayYear(
      agent.connectedAt.toLocal(),
    );
    final limits = state.limits;
    return [
      if (agent.mine)
        l10n.hostOrganizerAgentsConnectedByYou(date: connected)
      else if (agent.memberName case final member?)
        l10n.hostOrganizerAgentsConnectedByMember(name: member, date: connected)
      else
        l10n.hostOrganizerAgentsConnectedByFormerMember(date: connected),
      organizerAgentLastActive(context, agent, state.now),
      if (limits != null && limits.isOff(agent))
        switch (limits.hostToChange(agent)) {
          final host? => l10n.hostOrganizerAgentsOffFactOwner(
            name: organizerFirstName(host.displayName),
          ),
          null => l10n.hostOrganizerAgentsOffFact,
        }
      else if (agent.scopeTitles.isNotEmpty)
        agent.scopeTitles.join(' · '),
    ];
  }
}

/// When [agent] was last active, as its rows say it.
String organizerAgentLastActive(
  BuildContext context,
  AgentConnection agent,
  DateTime now,
) {
  final l10n = context.l10n;
  final activity = organizerAgentActivity(agent.lastActiveAt, now);
  return switch (activity.activity) {
    OrganizerAgentActivity.pastHour => l10n.hostOrganizerAgentsActivePastHour,
    OrganizerAgentActivity.hours => l10n.hostOrganizerAgentsActiveHours(
      hours: activity.count,
    ),
    OrganizerAgentActivity.days => l10n.hostOrganizerAgentsActiveDays(
      days: activity.count,
    ),
    OrganizerAgentActivity.date => l10n.hostOrganizerAgentsActiveOn(
      date: AppTimeFormatters.monthDayYear(agent.lastActiveAt.toLocal()),
    ),
  };
}

/// The [name] an agent gave itself, or "Unnamed agent".
String organizerAgentName(AppLocalizations l10n, String? name) =>
    name ?? l10n.hostOrganizerAgentsUnnamed;
