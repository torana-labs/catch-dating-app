import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The refunds the organizer owes guests and makes by hand, because the
/// payment's provider can't send one (#2718): each in its own currency, what
/// it was for and how long it has waited. Marking one records it only after
/// the owner confirms the guest already has the money; the guest sees the
/// refund from then on.
class OrganizerRefundsSection extends StatelessWidget {
  const OrganizerRefundsSection({
    super.key,
    required this.refunds,
    required this.now,
    required this.onConfirm,
    this.confirming = false,
    this.failed = false,
  });

  /// Oldest due first; at least one.
  final List<OrganizerRefund> refunds;
  final DateTime now;

  /// Records one refund the organizer already made.
  final ValueChanged<OrganizerRefund> onConfirm;

  /// One is being recorded, so no other can start.
  final bool confirming;

  /// The last one could not be recorded.
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String money(OrganizerRefund refund) =>
        hostSalesMoney(locale, refund.currency, refund.amountMinor);
    Future<void> confirm(OrganizerRefund refund) async {
      final confirmed = await showCatchAdaptiveDialog<bool>(
        context: context,
        title: l10n.hostOrganizerRefundConfirmTitle(amount: money(refund)),
        message: l10n.hostOrganizerRefundConfirmBody,
        actions: [
          CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
          CatchDialogAction(
            label: l10n.hostOrganizerRefundMarkRefunded,
            value: true,
            isDefault: true,
          ),
        ],
      );
      if (confirmed == true) onConfirm(refund);
    }

    // The how-to sits under the rows: a section's note is a one-line label
    // at the title's end, too short for it.
    return CatchStack(
      key: const ValueKey<String>('host-sales-refunds'),
      children: [
        CatchSection(
          title: l10n.hostOrganizerRefundsTitle,
          children: [
            for (final refund in refunds)
              CatchIndexRow(
                key: ValueKey<String>('host-sales-refund-${refund.paymentId}'),
                title: money(refund),
                subtitle: switch (refund.source) {
                  OrganizerRefundSource.publicEvent =>
                    l10n.hostOrganizerRefundSourcePublicEvent,
                  OrganizerRefundSource.offer =>
                    l10n.hostOrganizerRefundSourceOffer,
                  OrganizerRefundSource.form =>
                    l10n.hostOrganizerRefundSourceForm,
                },
                meta: l10n.hostOrganizerRefundDue(days: refund.daysDueAt(now)),
                density: CatchIndexRowSize.regular,
                onTap: null,
                end: CatchRowEnd.action(
                  label: l10n.hostSaleRefunded,
                  semanticLabel: l10n.hostOrganizerRefundMarkRefunded,
                  onPressed: confirming ? null : () => confirm(refund),
                ),
              ),
          ],
        ),
        CatchText(
          l10n.hostOrganizerRefundsNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (failed)
          CatchNotice.inline(
            key: const ValueKey<String>('host-sales-refunds-failed'),
            body: l10n.hostOrganizerRefundFailed,
            tone: CatchNoticeTone.warning,
          ),
      ],
    );
  }
}
