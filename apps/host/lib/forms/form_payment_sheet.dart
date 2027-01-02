import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_forms/domain/forms/host_form_payment_record.dart';
import 'package:catch_host_app/forms/form_payment_labels.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens [payment] in [HostFormPaymentSheet]. Answers with the response to
/// open, when [opensResponse] and the host asks for it.
Future<String?> showHostFormPayment(
  BuildContext context,
  HostFormPaymentRecord payment, {
  required Future<void> Function(String text) copyText,
  bool opensResponse = false,
}) => showCatchBottomSheet<String>(
  context: context,
  builder: (context) => HostFormPaymentSheet(
    payment: payment,
    onOpenResponse: opensResponse && payment.responseId != null
        ? () => Navigator.of(context).pop(payment.responseId)
        : null,
    onCopy: (text) async {
      await copyText(text);
      if (context.mounted) {
        showCatchNotice(context, context.l10n.hostOnboardingDoneCopied);
      }
    },
  ),
);

/// One fee payment: what its status means, test-mode help, the amount and
/// any refund, when it started, changed, was captured and was submitted,
/// and the receipt and provider references (each with Copy), with Open
/// response when the payment belongs to one.
class HostFormPaymentSheet extends StatelessWidget {
  const HostFormPaymentSheet({
    super.key,
    required this.payment,
    required this.onOpenResponse,
    required this.onCopy,
  });

  final HostFormPaymentRecord payment;

  /// Opens the response the payment was made with; null hides it.
  final VoidCallback? onOpenResponse;

  /// Copies a reference for the host to paste elsewhere.
  final ValueChanged<String> onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final references = [
      (l10n.hostFormPaymentsReceipt, payment.receipt),
      if (payment.providerOrderId case final order?)
        (l10n.hostFormPaymentsOrderReference, order),
      if (payment.providerPaymentId case final id?)
        (l10n.hostFormPaymentsPaymentReference, id),
      if (payment.providerRefundId case final refund?)
        (l10n.hostFormPaymentsRefundReference, refund),
    ];
    return CatchSheet.sections(
      [
        if (payment.mode == HostFormPaymentMode.test)
          CatchNotice.inline(
            body: l10n.hostFormPaymentsTestHelp,
            tone: CatchNoticeTone.neutral,
          ),
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostFormPaymentsAmount,
              value: hostFormPaymentAmountText(
                payment.amountPaise,
                currencyCode: payment.currency,
              ),
            ),
            if (payment.refundedAmountPaise > 0)
              CatchFactRow(
                label: l10n.hostFormPaymentsRefundAmount,
                value: hostFormPaymentAmountText(
                  payment.refundedAmountPaise,
                  currencyCode: payment.currency,
                ),
              ),
            for (final (title, at) in [
              (l10n.hostFormPaymentsStarted, payment.createdAt),
              (l10n.hostFormPaymentsUpdated, payment.updatedAt),
              if (payment.capturedAt case final captured?)
                (l10n.hostFormPaymentsCapturedAt, captured),
              if (payment.submittedAt case final submitted?)
                (l10n.hostFormPaymentsSubmittedAt, submitted),
            ])
              CatchFactRow(
                label: title,
                value: AppTimeFormatters.dateTime(at.toLocal()),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostFormPaymentsReferences,
          children: [
            for (final (title, value) in references)
              CatchFactRow(
                label: title,
                value: value,
                action: CatchRowEndAction(
                  label: l10n.hostFormsShareCopy,
                  onPressed: () => onCopy(value),
                ),
              ),
          ],
        ),
      ],
      title: hostFormPaymentStatusText(l10n, payment.status),
      subtitle: hostFormPaymentStatusHelpText(l10n, payment.status),
      primary: payment.responseId != null && onOpenResponse != null
          ? CatchDockAction(
              key: const ValueKey<String>('host-form-payment-open-response'),
              label: l10n.hostFormPaymentsOpenResponse,
              onPressed: onOpenResponse,
            )
          : null,
    );
  }
}
