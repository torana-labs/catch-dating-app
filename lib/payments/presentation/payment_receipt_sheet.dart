import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/payments/domain/payment.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_body.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One payment's receipt: what was paid and where it stands, the payment
/// and order references support asks for, and how to get help when the
/// booking failed or its refund needs review.
class PaymentReceiptSheet extends StatelessWidget {
  const PaymentReceiptSheet({super.key, required this.row, this.onHelp});

  final PaymentHistoryRow row;
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final payment = row.payment;
    final status = paymentStatusPresentation(payment, l10n);
    final needsHelp =
        payment.signUpFailed ||
        payment.cancellationRefund?.state ==
            PaymentCancellationRefundState.reviewRequired;
    return CatchSheet.standard(
      title:
          row.eventTitle ?? l10n.coreAppErrorMessageVisiblecopyEventUnavailable,
      child: CatchStack(
        gap: CatchStackGap.g24,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                EventFormatters.priceInPaise(
                  payment.amount,
                  currencyCode: payment.currency,
                ),
                variant: CatchTextVariant.displaySm,
                numeric: true,
              ),
              CatchText(
                status.label,
                variant: CatchTextVariant.titleRow,
                tone: switch (status.tone) {
                  CatchBadgeTone.success => CatchTextTone.success,
                  CatchBadgeTone.warning => CatchTextTone.warning,
                  CatchBadgeTone.danger => CatchTextTone.danger,
                  _ => CatchTextTone.secondary,
                },
              ),
              if (status.detail case final detail?)
                CatchText(
                  detail,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
          CatchSection(
            children: [
              _ReceiptLine(
                label: l10n.paymentsPaymentHistoryScreenTitleDate,
                value: AppTimeFormatters.dateTime(payment.createdAt),
              ),
              _ReceiptLine(
                label: l10n.paymentsPaymentHistoryScreenTitlePaymentId,
                value: payment.paymentId,
              ),
              _ReceiptLine(
                label: l10n.paymentsPaymentHistoryScreenTitleOrderId,
                value: payment.orderId,
              ),
            ],
          ),
          if (needsHelp)
            CatchButton(
              label: l10n.paymentsPaymentHistoryScreenLabelGetHelpWithThis,
              leading: CatchIcon(CatchIcons.help),
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onHelp,
            ),
        ],
      ),
    );
  }
}

/// A reference on the receipt: its name above the value, which can be long.
class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return CatchIndexRow(
      title: label,
      subtitle: value,
      density: CatchIndexRowSize.compact,
      onTap: null,
    );
  }
}
