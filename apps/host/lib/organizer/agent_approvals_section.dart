import 'package:catch_host_app/organizer/agents_body.dart';
import 'package:catch_host_app/organizer/agents_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The blocks above the connected agents: how the last answer ended, then
/// each request with everything it would do, the exact text included, and
/// Approve and Decline. Empty when nothing was asked.
List<Widget> organizerAgentApprovals(
  BuildContext context, {
  required OrganizerAgentApprovalsState state,
  required void Function(AgentApproval, AgentApprovalDecision) onDecide,
  required ValueChanged<String> onReviewPlan,
  required VoidCallback onRetry,
}) {
  final l10n = context.l10n;
  final answer = state.answer;
  final notice = answer == null ? null : _answerWords(l10n, answer);
  return [
    if (notice != null)
      Semantics(
        liveRegion: true,
        child: CatchNotice.inline(
          key: const ValueKey<String>('organizer-agent-answer'),
          title: notice.title,
          body: notice.body,
          tone: notice.tone,
        ),
      ),
    if (state.failed)
      CatchNotice.inline(
        key: const ValueKey<String>('organizer-agent-approvals-failed'),
        body: l10n.hostOrganizerAgentsApprovalsLoadFailed,
        tone: CatchNoticeTone.danger,
        actions: [
          CatchNoticeAction.reload(
            label: l10n.sharedActionTryAgain,
            onPressed: onRetry,
          ),
        ],
      ),
    if (state.approvals.isNotEmpty)
      CatchSection(
        title: l10n.hostOrganizerAgentsApprovalsTitle,
        dividers: CatchSectionPlacement.none,
        children: [
          CatchStack(
            children: [
              for (final approval in state.approvals)
                OrganizerAgentApprovalCard(
                  key: ValueKey<String>('organizer-approval-${approval.id}'),
                  approval: approval,
                  answering: state.answering?.id == approval.id
                      ? state.answering?.decision
                      : null,
                  unopened:
                      state.unopened != null &&
                      state.unopened == approval.eventId,
                  onReviewPlan: onReviewPlan,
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

/// How [answer] ended, in words, and how serious it is.
({String? title, String body, CatchNoticeTone tone}) _answerWords(
  AppLocalizations l10n,
  OrganizerAgentAnswer answer,
) => switch (answer.kind) {
  OrganizerAgentAnswerKind.approved => (
    title: answer.lines.isEmpty ? null : answer.headline,
    body: answer.lines.isEmpty ? answer.headline : answer.lines.join('\n'),
    tone: CatchNoticeTone.success,
  ),
  OrganizerAgentAnswerKind.declined => (
    title: null,
    body: l10n.hostOrganizerAgentsApprovalDeclined,
    tone: CatchNoticeTone.neutral,
  ),
  OrganizerAgentAnswerKind.changed => (
    title: null,
    body: l10n.hostOrganizerAgentsApprovalChanged,
    tone: CatchNoticeTone.warning,
  ),
  OrganizerAgentAnswerKind.gone => (
    title: null,
    body: l10n.hostOrganizerAgentsApprovalGone,
    tone: CatchNoticeTone.warning,
  ),
  OrganizerAgentAnswerKind.refused => (
    title: null,
    body: answer.headline,
    tone: CatchNoticeTone.danger,
  ),
  OrganizerAgentAnswerKind.unconfirmed => (
    title: null,
    body: l10n.hostOrganizerAgentsApprovalFailed,
    tone: CatchNoticeTone.danger,
  ),
};

/// One request from the member's agent: everything it would do, who asked
/// and when it runs out, then Approve and Decline.
class OrganizerAgentApprovalCard extends StatelessWidget {
  const OrganizerAgentApprovalCard({
    super.key,
    required this.approval,
    required this.answering,
    required this.onDecide,
    required this.onReviewPlan,
    this.unopened = false,
  });

  final AgentApproval approval;

  /// The answer on its way for this request; null when none is.
  final AgentApprovalDecision? answering;

  /// Null while any request is being answered.
  final ValueChanged<AgentApprovalDecision>? onDecide;

  /// Opens the page where an event's whole plan is read, changed and approved.
  final ValueChanged<String> onReviewPlan;

  /// That page did not open.
  final bool unopened;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final decide = onDecide;
    final eventId = approval.eventId;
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
              date: AppTimeFormatters.monthDay(approval.askedAt.toLocal()),
              deadline: AppTimeFormatters.monthDayTime(
                approval.approveBy.toLocal(),
              ),
            ),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          if (unopened)
            CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              body: l10n.safetySettingsScreenExternalLinkOpenFailed,
            ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              if (eventId != null)
                CatchButton(
                  key: ValueKey<String>('organizer-approval-review-$eventId'),
                  label: l10n.hostOrganizerAgentsReviewPlan,
                  onPressed: () => onReviewPlan(eventId),
                ),
              for (final (decision, label, variant) in [
                if (eventId == null)
                  (
                    AgentApprovalDecision.approve,
                    l10n.hostOrganizerAgentsApprove,
                    CatchButtonVariant.primary,
                  ),
                // One that already started can only be finished.
                if (!approval.started)
                  (
                    AgentApprovalDecision.decline,
                    l10n.hostOrganizerAgentsDecline,
                    CatchButtonVariant.secondary,
                  ),
              ])
                CatchButton(
                  key: ValueKey<String>(
                    'organizer-approval-${decision.name}-${approval.id}',
                  ),
                  label: label,
                  variant: variant,
                  status: answering == decision
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: decide == null ? null : () => decide(decision),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
