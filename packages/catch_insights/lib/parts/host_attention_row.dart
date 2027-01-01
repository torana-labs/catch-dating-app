import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What one thing to do says: its title, and the line under it. The page it
/// lives on shows the same line, so the two always agree.
@immutable
class HostAttentionCopy {
  const HostAttentionCopy({required this.title, required this.body});

  factory HostAttentionCopy.of(HostAttentionItem item, AppLocalizations l10n) {
    final eventName =
        item.context.eventName ?? l10n.hostTodayAttentionFallbackEvent;
    final subjectLabel =
        item.context.subjectLabel ?? l10n.hostTodayAttentionFallbackSubject;
    final provider = item.context.provider ?? subjectLabel;
    final count = item.context.count ?? 0;
    final days = item.context.days ?? 0;
    return switch (item.kind) {
      HostAttentionKind.eventLiveOperations => HostAttentionCopy(
        title: l10n.hostTodayAttentionLiveTitle,
        body: l10n.hostTodayAttentionLiveBody(eventName: eventName),
      ),
      HostAttentionKind.eventAssistanceCaseReview => HostAttentionCopy(
        title: l10n.eventAssistanceHelpTitle,
        body: l10n.hostTodayAttentionHelpBody(
          count: count,
          eventName: eventName,
        ),
      ),
      HostAttentionKind.eventAssistanceDeliveryReview => HostAttentionCopy(
        title: l10n.eventAssistanceDeliveryTitle,
        body: l10n.hostTodayAttentionDeliveryBody(
          count: count,
          eventName: eventName,
        ),
      ),
      HostAttentionKind.eventWaitlistReview => HostAttentionCopy(
        title: l10n.hostTodayAttentionWaitlistTitle(count: count),
        body: eventName,
      ),
      HostAttentionKind.eventJoinRequestReview => HostAttentionCopy(
        title: l10n.hostTodayAttentionJoinTitle(count: count),
        body: eventName,
      ),
      HostAttentionKind.applicationReview => HostAttentionCopy(
        title: l10n.hostTodayAttentionApplicationTitle,
        body: l10n.hostTodayAttentionApplicationBody(
          subjectLabel: subjectLabel,
        ),
      ),
      HostAttentionKind.providerSyncFailure => HostAttentionCopy(
        title: l10n.hostTodayAttentionProviderTitle,
        body: l10n.hostTodayAttentionProviderBody(eventName: eventName),
      ),
      // An alert brings its own line: who needs what.
      HostAttentionKind.momentStaffAttention => HostAttentionCopy(
        title: item.context.subjectLabel ?? l10n.hostTodayAttentionGenericTitle,
        body: l10n.hostTodayAttentionAlertBody,
      ),
      HostAttentionKind.formAutomationFailure => HostAttentionCopy(
        title: l10n.hostTodayAttentionAutomationTitle,
        body: l10n.hostTodayAttentionAutomationBody(subjectLabel: subjectLabel),
      ),
      HostAttentionKind.payoutSetup => HostAttentionCopy(
        title: l10n.hostTodayAttentionPayoutTitle,
        body: count > 1
            ? l10n.hostTodayAttentionPayoutBodyMore(
                eventName: eventName,
                count: count - 1,
              )
            : l10n.hostTodayAttentionPayoutBody(eventName: eventName),
      ),
      HostAttentionKind.attendanceSync => HostAttentionCopy(
        title: l10n.hostTodayAttentionAttendanceTitle,
        body: l10n.hostTodayAttentionAttendanceBody(eventName: eventName),
      ),
      HostAttentionKind.eventOfferPaymentFollowUp => HostAttentionCopy(
        title: l10n.hostTodayAttentionOfferPaymentTitle,
        body: l10n.hostTodayAttentionOfferPaymentBody(
          count: count,
          eventName: eventName,
        ),
      ),
      HostAttentionKind.refundByHand => HostAttentionCopy(
        title: l10n.hostTodayRefundsTitle(count: count),
        body: count > 1
            ? l10n.hostTodayRefundsBody(amount: subjectLabel, days: days)
            : l10n.hostTodayRefundBody(amount: subjectLabel, days: days),
      ),
      HostAttentionKind.agentApproval => HostAttentionCopy(
        title: l10n.hostTodayAgentApprovalsTitle,
        body: count > 1
            ? l10n.hostTodayAgentApprovalsMore(
                headline: subjectLabel,
                count: count - 1,
              )
            : subjectLabel,
      ),
      HostAttentionKind.billPayment => HostAttentionCopy(
        title: item.urgency == HostAttentionUrgency.immediate
            ? l10n.hostTodayTodoBillOverdue
            : l10n.hostTodayTodoBillDue,
        body: l10n.hostOrganizerTabBillDue(
          period: subjectLabel,
          date: AppTimeFormatters.monthDay(item.dueAt),
        ),
      ),
      HostAttentionKind.paymentConnectionBroken => HostAttentionCopy(
        title: l10n.hostTodayTodoReconnectPayments,
        body: l10n.hostOrganizerTabPaidBroken(provider: provider),
      ),
      HostAttentionKind.paymentConnectionUnfinished => HostAttentionCopy(
        title: l10n.hostTodayAttentionPayoutTitle,
        body: l10n.hostOrganizerTabPaidConnecting(provider: provider),
      ),
      HostAttentionKind.whatsappConnectionBroken => HostAttentionCopy(
        title: l10n.hostTodayTodoReconnectWhatsapp,
        body: l10n.hostOrganizerTabWhatsappBroken,
      ),
      HostAttentionKind.whatsappConnectionUnfinished => HostAttentionCopy(
        title: l10n.hostTodayTodoFinishWhatsapp,
        body: l10n.hostOrganizerTabWhatsappStep,
      ),
      HostAttentionKind.webAddressBroken => HostAttentionCopy(
        title: l10n.hostTodayTodoFixWebAddress,
        body: l10n.hostOrganizerTabWebAddressBroken(address: subjectLabel),
      ),
      HostAttentionKind.webAddressUnfinished => HostAttentionCopy(
        title: l10n.hostTodayTodoFinishWebAddress,
        body: l10n.hostOrganizerTabWebAddressStep(address: subjectLabel),
      ),
      HostAttentionKind.firstPerson => HostAttentionCopy(
        title: l10n.hostTodaySetupPeopleTitle,
        body: l10n.hostTodaySetupPeopleBody,
      ),
      HostAttentionKind.dressRehearsal => HostAttentionCopy(
        title: l10n.hostTodaySetupPracticeTitle,
        body: l10n.hostTodaySetupPracticeBody,
      ),
      HostAttentionKind.organizerPage => HostAttentionCopy(
        title: l10n.hostTodaySetupPageTitle,
        body: l10n.hostTodaySetupPageBody,
      ),
      // Drafts and contacts left on this phone have rows of their own, and
      // nothing says yet when the rest count.
      HostAttentionKind.eventDraft ||
      HostAttentionKind.weeklyDrafts ||
      HostAttentionKind.eventChanges ||
      HostAttentionKind.weddingContacts ||
      HostAttentionKind.eventSuccessPreparation ||
      HostAttentionKind.roomLayoutSetup ||
      HostAttentionKind.eventStaffing ||
      HostAttentionKind.formResponseReview ||
      HostAttentionKind.inboxReply ||
      HostAttentionKind.postEventReconciliation => HostAttentionCopy(
        title: l10n.hostTodayAttentionGenericTitle,
        body: l10n.hostTodayAttentionGenericBody,
      ),
    };
  }

  final String title;
  final String body;
}

/// The marker tone of an item: now is a warning, soon is information, and
/// work that only comes up later is a plain fact. Green would say it is done.
CatchIndexRowTone hostAttentionTone(HostAttentionItem item) =>
    switch (item.urgency) {
      HostAttentionUrgency.immediate => CatchIndexRowTone.warning,
      HostAttentionUrgency.soon => CatchIndexRowTone.info,
      HostAttentionUrgency.upcoming => CatchIndexRowTone.neutral,
    };

/// One thing to do as a system list row: what it is and the line under it,
/// ahead of them the tone of how soon. Tapping it goes to its destination.
/// Optional work has no tone: there is no hurry to show.
class HostAttentionRow extends StatelessWidget {
  const HostAttentionRow({super.key, required this.item, this.onOpen});

  final HostAttentionItem item;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final copy = HostAttentionCopy.of(item, context.l10n);
    return CatchIndexRow(
      title: copy.title,
      subtitle: copy.body,
      onTap: onOpen,
      marker: item.kind.level == HostAttentionLevel.whenYouHaveTime
          ? null
          : hostAttentionTone(item),
      end: const CatchRowEnd.opens(),
      density: CatchIndexRowSize.roomy,
    );
  }
}
