import 'dart:async';

import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The refunds the organizer owes guests and makes by hand, because the
/// payment's provider can't send one (#2718): each in its own currency, what
/// it was for and how long it has waited. Marking one records it only after
/// the owner confirms the guest already has the money; the guest sees the
/// refund from then on. A host who sees sales reads the same rows without the
/// action.
class OrganizerRefundsSection extends StatelessWidget {
  const OrganizerRefundsSection({
    super.key,
    required this.refunds,
    required this.now,
    required this.onConfirm,
    this.ownerName,
    this.confirmingId,
    this.failed = false,
  });

  /// Oldest due first; at least one.
  final List<OrganizerRefund> refunds;
  final DateTime now;

  /// Records one refund the owner already made; null for anyone else.
  final ValueChanged<OrganizerRefund>? onConfirm;

  /// Who makes the refunds, when it isn't the reader.
  final String? ownerName;

  /// The payment whose refund is being recorded; the others wait for it.
  final String? confirmingId;

  /// The last one could not be recorded.
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String money(OrganizerRefund refund) =>
        hostSalesMoney(locale, refund.currency, refund.amountMinor);
    String detail(OrganizerRefund refund) {
      final item =
          refund.itemName ??
          switch (refund.source) {
            OrganizerRefundSource.publicEvent =>
              l10n.hostOrganizerRefundSourcePublicEvent,
            OrganizerRefundSource.offer => l10n.hostOrganizerRefundSourceOffer,
            OrganizerRefundSource.form => l10n.hostOrganizerRefundSourceForm,
          };
      final guest = refund.guestName;
      return guest == null
          ? item
          : l10n.hostOrganizerRefundDetail(guest: guest, item: item);
    }

    Future<void> confirm(OrganizerRefund refund) async {
      if (confirmingId != null) return;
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
      if (confirmed == true) onConfirm?.call(refund);
    }

    String support(OrganizerRefund refund) => [
      detail(refund),
      l10n.hostOrganizerRefundDue(days: refund.daysDueAt(now)),
    ].join(' · ');

    return CatchStack(
      key: const ValueKey<String>('host-sales-refunds'),
      children: [
        if (failed)
          CatchNotice.inline(
            key: const ValueKey<String>('host-sales-refunds-failed'),
            body: l10n.hostOrganizerRefundFailed,
            tone: CatchNoticeTone.danger,
          ),
        CatchSection(
          title: l10n.hostOrganizerRefundsTitle,
          note: onConfirm == null
              ? l10n.hostOrganizerRefundsNoteHost(owner: ownerName ?? '')
              : l10n.hostOrganizerRefundsNote,
          children: [
            for (final refund in refunds)
              if (onConfirm == null)
                CatchFactRow(
                  key: ValueKey<String>(
                    'host-sales-refund-${refund.paymentId}',
                  ),
                  label: support(refund),
                  value: money(refund),
                )
              else
                CatchTaskRow.action(
                  key: ValueKey<String>(
                    'host-sales-refund-${refund.paymentId}',
                  ),
                  title: money(refund),
                  support: support(refund),
                  action: CatchRowEndAction(
                    label: l10n.hostOrganizerRefundMarkRefunded,
                    busy: refund.paymentId == confirmingId,
                    onPressed: () => unawaited(confirm(refund)),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}
