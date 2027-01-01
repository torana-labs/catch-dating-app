import 'package:catch_host_app/organizer/agent_approvals_section.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_organizers/domain/agent_connection.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    required this.onReviewPlan,
    required this.onRetryApprovals,
    required this.onActivity,
    required this.onDisconnect,
    required this.onChangeAccess,
    required this.onCopyAddress,
  });

  final OrganizerAgentsState state;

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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final approvals = organizerAgentApprovals(
      context,
      state: state.approvals,
      onDecide: onDecide,
      onReviewPlan: onReviewPlan,
      onRetry: onRetryApprovals,
    );
    final limits = state.limits;
    final mine = limits?.mine ?? AgentLimit.same;
    if (state.agents.isEmpty && limits != null && mine == AgentLimit.off) {
      return CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
          ...approvals,
          CatchEmptyState(
            icon: CatchIcons.locked,
            title: l10n.hostOrganizerAgentsOffEmptyTitle,
            message: l10n.hostOrganizerAgentsOffEmptyBody(
              owner: limits.ownerName,
            ),
          ),
        ],
      );
    }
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
                if (state.copyFailure case final error?)
                  CatchLocalizedErrorBanner(error),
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
        if (limits != null && mine != AgentLimit.same)
          CatchNotice.inline(
            title: mine == AgentLimit.off
                ? l10n.hostOrganizerAgentsOffTitle(owner: limits.ownerName)
                : l10n.hostOrganizerAgentsLimitedTitle(owner: limits.ownerName),
            body: mine == AgentLimit.off
                ? l10n.hostOrganizerAgentsOffBody
                : l10n.hostOrganizerAgentsLimitedBody,
          ),
        CatchSection(
          title: l10n.hostOrganizerAgentsConnectedTitle,
          children: [
            for (final agent in state.agents) ...[
              if (state.stillConnected case (
                :final id,
                :final error,
              ) when id == agent.id)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.organizer,
                ),
              CatchIndexRow(
                key: ValueKey<String>('organizer-agent-${agent.id}'),
                title: organizerAgentName(l10n, agent.agentName),
                titleMaxLines: 2,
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
                        if (limits?.hostToChange(agent) case final host?)
                          CatchButton(
                            key: ValueKey<String>(
                              'organizer-agent-access-${agent.id}',
                            ),
                            label: l10n.hostOrganizerAgentsChangeAccess,
                            semanticsLabel: l10n
                                .hostOrganizerAgentsChangeAccessLabel(
                                  agent: organizerAgentName(
                                    l10n,
                                    agent.agentName,
                                  ),
                                ),
                            variant: CatchButtonVariant.secondary,
                            size: CatchButtonSize.sm,
                            onPressed: () => onChangeAccess(host),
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
                          onPressed: () {
                            if (!state.disconnecting) onDisconnect(agent);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Who connected [agent] and when, when it was last active, and what it can
  /// do.
  List<String> _facts(BuildContext context, AgentConnection agent) {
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
