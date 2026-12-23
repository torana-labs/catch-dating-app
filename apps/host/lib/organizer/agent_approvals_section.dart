import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The blocks above the connected agents: how the last answer ended, then
/// each request with everything it would do, the exact text included, and
/// Approve and Decline. Empty when nothing was asked.
List<Widget> organizerAgentApprovals(
  BuildContext context, {
  required OrganizerAgentApprovalsState state,
  required void Function(AgentApproval, AgentApprovalDecision) onDecide,
  required VoidCallback onRetry,
}) {
  final l10n = context.l10n;
  return [
    if (state.answer case final answer?) _AnswerNotice(answer: answer),
    if (state.failed)
      CatchNotice.inline(
        key: const ValueKey<String>('organizer-agent-approvals-failed'),
        body: l10n.hostOrganizerAgentsApprovalsLoadFailed,
        tone: CatchNoticeTone.danger,
        action: CatchNoticeAction(
          label: l10n.sharedActionTryAgain,
          onPressed: onRetry,
        ),
      ),
    if (state.approvals.isNotEmpty)
      CatchSection(
        title: l10n.hostOrganizerAgentsApprovalsTitle,
        dividers: CatchSectionPlacement.none,
        children: [
          CatchStack(
            children: [
              for (final approval in state.approvals)
                _ApprovalCard(
                  key: ValueKey<String>('organizer-approval-${approval.id}'),
                  approval: approval,
                  answering: state.answering?.id == approval.id
                      ? state.answering?.decision
                      : null,
                  onDecide: state.answering == null
                      ? (decision) => onDecide(approval, decision)
                      : null,
                ),
            ],
          ),
        ],
      ),
  ];
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    super.key,
    required this.approval,
    required this.answering,
    required this.onDecide,
  });

  final AgentApproval approval;

  /// The answer on its way for this request; null when none is.
  final AgentApprovalDecision? answering;

  /// Null while any request is being answered.
  final ValueChanged<AgentApprovalDecision>? onDecide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final decide = onDecide;
    CatchButton button(
      AgentApprovalDecision decision,
      String label,
      CatchButtonVariant variant,
    ) => CatchButton(
      key: ValueKey<String>(
        'organizer-approval-${decision.name}-${approval.id}',
      ),
      label: label,
      variant: variant,
      status: answering == decision
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle,
      onPressed: decide == null ? null : () => decide(decision),
    );
    return CatchSurface(
      child: CatchStack(
        align: CatchStackAlign.start,
        children: [
          CatchStack(
            gap: CatchStackGap.g4,
            align: CatchStackAlign.start,
            children: [
              CatchText(approval.headline, variant: CatchTextVariant.titleRow),
              for (final line in approval.lines)
                CatchText(line, variant: CatchTextVariant.bodySmall),
            ],
          ),
          CatchText(
            l10n.hostOrganizerAgentsApprovalAsked(
              agent: organizerAgentName(l10n, approval.agentName),
              date: DateFormat.MMMd(locale).format(approval.askedAt.toLocal()),
              deadline: DateFormat.MMMd(
                locale,
              ).add_jm().format(approval.approveBy.toLocal()),
            ),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              button(
                AgentApprovalDecision.approve,
                l10n.hostOrganizerAgentsApprove,
                CatchButtonVariant.primary,
              ),
              // One that already started can only be finished.
              if (!approval.started)
                button(
                  AgentApprovalDecision.decline,
                  l10n.hostOrganizerAgentsDecline,
                  CatchButtonVariant.secondary,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnswerNotice extends StatelessWidget {
  const _AnswerNotice({required this.answer});

  final OrganizerAgentAnswer answer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (String text, CatchNoticeTone tone) = switch (answer.kind) {
      OrganizerAgentAnswerKind.approved => (
        answer.lines.join('\n'),
        CatchNoticeTone.success,
      ),
      OrganizerAgentAnswerKind.declined => (
        l10n.hostOrganizerAgentsApprovalDeclined,
        CatchNoticeTone.neutral,
      ),
      OrganizerAgentAnswerKind.changed => (
        l10n.hostOrganizerAgentsApprovalChanged,
        CatchNoticeTone.warning,
      ),
      OrganizerAgentAnswerKind.gone => (
        l10n.hostOrganizerAgentsApprovalGone,
        CatchNoticeTone.warning,
      ),
      OrganizerAgentAnswerKind.refused => (
        answer.headline,
        CatchNoticeTone.danger,
      ),
      OrganizerAgentAnswerKind.unconfirmed => (
        l10n.hostOrganizerAgentsApprovalFailed,
        CatchNoticeTone.danger,
      ),
    };
    final approved = answer.kind == OrganizerAgentAnswerKind.approved;
    return Semantics(
      liveRegion: true,
      child: CatchNotice.inline(
        key: const ValueKey<String>('organizer-agent-answer'),
        title: approved && text.isNotEmpty ? answer.headline : null,
        body: approved && text.isEmpty ? answer.headline : text,
        tone: tone,
      ),
    );
  }
}
