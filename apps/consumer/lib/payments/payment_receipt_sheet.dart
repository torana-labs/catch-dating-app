import 'package:catch_consumer_app/payments/payment_history_body.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One payment's receipt: what was paid and where it stands, the payment
/// and order references support asks for, and how to get help when the
/// booking failed or its refund needs review.
class PaymentReceiptSheet extends StatelessWidget {
  const PaymentReceiptSheet({
    super.key,
    required this.payment,
    required this.eventTitle,
    this.eventTime,
    this.onHelp,
  });

  final Payment payment;

  /// The night paid for; null when its card did not load.
  final String? eventTitle;

  /// When the night starts; null when its card did not load.
  final DateTime? eventTime;
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = paymentStatusPresentation(payment, l10n);
    final needsHelp =
        payment.signUpFailed ||
        payment.cancellationRefund?.state ==
            PaymentCancellationRefundState.reviewRequired;
    return CatchSheet.standard(
      title: eventTitle ?? l10n.coreAppErrorMessageVisiblecopyEventUnavailable,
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
              if (eventTime case final eventTime?)
                CatchIndexRow(
                  title: l10n.paymentsReceiptEventDate,
                  subtitle: AppTimeFormatters.dateTime(eventTime),
                  density: CatchIndexRowSize.compact,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              CatchIndexRow(
                title: l10n.paymentsPaymentHistoryScreenTitleDate,
                subtitle: AppTimeFormatters.dateTime(payment.createdAt),
                density: CatchIndexRowSize.compact,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
              CatchIndexRow(
                title: l10n.paymentsPaymentHistoryScreenTitlePaymentId,
                subtitle: payment.paymentId,
                density: CatchIndexRowSize.compact,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
              CatchIndexRow(
                title: l10n.paymentsPaymentHistoryScreenTitleOrderId,
                subtitle: payment.orderId,
                density: CatchIndexRowSize.compact,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
            ],
          ),
          if (needsHelp)
            CatchButton(
              label: l10n.paymentsPaymentHistoryScreenLabelGetHelpWithThis,
              leading: CatchIcon(CatchIcons.help),
              fullWidth: true,
              onPressed: onHelp,
            ),
        ],
      ),
    );
  }
}
