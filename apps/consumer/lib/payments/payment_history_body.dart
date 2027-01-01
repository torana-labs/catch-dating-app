import 'package:catch_consumer_app/payments/payment_history_keys.dart';
import 'package:catch_consumer_app/payments/payment_history_state.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Payments and refunds in board order: a notice for the refunds still on
/// their way, every payment newest first, then how refunds are decided.
/// Each row opens its receipt.
class PaymentHistoryBody extends StatelessWidget {
  const PaymentHistoryBody({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onRetry,
    required this.onSignIn,
    required this.onFindEvents,
  });

  final PaymentHistoryState state;
  final ValueChanged<PaymentHistoryRow> onOpen;
  final ValueChanged<PaymentHistoryRetry> onRetry;
  final VoidCallback onSignIn;
  final VoidCallback onFindEvents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<PaymentHistoryViewModel>(
      data: _data(context),
      sample: PaymentHistoryViewModel.sample,
      sectionsBuilder: (history) => [
        if (_refundsCopy(l10n, history.refundsOnTheirWay) case final refunds?)
          CatchNotice.inline(
            key: const ValueKey<String>('payment-history-refunds'),
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.refresh,
            title: refunds.title,
            body: refunds.body,
          ),
        if (history.eventTitleStatus == PaymentEventTitleStatus.error)
          CatchNotice.inline(
            key: const ValueKey<String>('payment-history-titles-failed'),
            body: l10n.paymentsHistoryEventNamesFailed,
            tone: CatchNoticeTone.warning,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.paymentsHistoryRetry,
                onPressed: () => onRetry(PaymentHistoryRetry.eventTitles),
              ),
            ],
          ),
        CatchSkeleton.content(
          enabled: history.eventTitleStatus == PaymentEventTitleStatus.loading,
          child: CatchSection(
            title: l10n.paymentsHistoryPaidTitle,
            children: [
              for (final row in history.rows)
                PaymentHistoryRowTile(row: row, onTap: () => onOpen(row)),
            ],
          ),
        ),
        CatchText(
          l10n.paymentsHistoryRefundPolicyNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }

  CatchData<PaymentHistoryViewModel> _data(BuildContext context) {
    final l10n = context.l10n;
    final retry = state.retry;
    return switch (state) {
      PaymentHistoryState(status: PaymentHistoryStatus.loading) =>
        const CatchData.loading(),
      PaymentHistoryState(status: PaymentHistoryStatus.signedOut) =>
        CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.locked,
            title: l10n.paymentsPaymentHistoryScreenTitleSignInRequired,
            message: l10n.paymentsPaymentHistoryScreenMessageSignInAgainTo,
            actions: [
              CatchButton(label: l10n.sharedActionSignIn, onPressed: onSignIn),
            ],
          ),
        ),
      PaymentHistoryState(:final error?) => catchDataFailed(
        context,
        error,
        failed: l10n.paymentsHistoryFailed,
        errorContext: AppErrorContext.payments,
        onRetry: retry == null ? null : () => onRetry(retry),
      ),
      PaymentHistoryState(:final history?) when !history.isEmpty =>
        CatchData.ready(history),
      _ => CatchData.empty(
        CatchEmptyState(
          icon: CatchIcons.receipt,
          title: l10n.paymentsPaymentHistoryScreenTitleNoPaymentsYet,
          message:
              l10n.paymentsPaymentHistoryScreenMessageEventBookingsAndRefunds,
          actions: [
            CatchButton(
              label: l10n.sharedActionFindEvents,
              onPressed: onFindEvents,
            ),
          ],
        ),
      ),
    };
  }
}

/// What to say about the refunds still being returned: one names its event,
/// several add up. Null when nothing is on its way.
({String title, String body})? _refundsCopy(
  AppLocalizations l10n,
  List<PaymentHistoryRow> refunds,
) {
  if (refunds.isEmpty) return null;
  // Different currencies never add up, so each one gets its own total.
  final totals = <String, int>{};
  for (final row in refunds) {
    if (row.payment.cancellationRefund case final refund?) {
      final due = refund.targetAmountMinor - refund.confirmedAmountMinor;
      totals.update(
        row.payment.currency,
        (total) => total + due,
        ifAbsent: () => due,
      );
    }
  }
  final amount = [
    for (final MapEntry(key: currency, value: total) in totals.entries)
      EventFormatters.priceInPaise(total, currencyCode: currency),
  ].join(' · ');
  if (refunds.length > 1) {
    return (
      title: l10n.paymentsHistoryRefundsOnTheirWay(amount: amount),
      body: l10n.paymentsHistoryRefundsOnTheirWayBody,
    );
  }
  return (
    title: l10n.paymentsHistoryRefundOnItsWay(amount: amount),
    body: refunds.first.payment.signUpFailed
        ? l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReservedd0a580
        : l10n.paymentsHistoryRefundOnItsWayBody(
            eventTitle:
                refunds.first.eventTitle ??
                l10n.coreAppErrorMessageVisiblecopyEventUnavailable,
          ),
  );
}

/// One payment: the event's name, the day it ran, what
/// was paid and where the payment stands.
class PaymentHistoryRowTile extends StatelessWidget {
  const PaymentHistoryRowTile({
    super.key,
    required this.row,
    required this.onTap,
  });

  final PaymentHistoryRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final payment = row.payment;
    final card = row.card;
    final title = row.titleLoading
        ? CatchSkeleton.sampleRecordTitle
        : row.eventTitle ?? l10n.coreAppErrorMessageVisiblecopyEventUnavailable;
    final status = paymentStatusPresentation(payment, l10n);
    final day = AppTimeFormatters.weekdayDayMonth(
      card?.startTime ?? payment.createdAt,
    );
    final cancelled = card?.isCancelled ?? false;
    return CatchIndexRow(
      key: PaymentHistoryKeys.paymentTile(payment.id),
      title: title,
      subtitle: cancelled ? l10n.paymentsHistoryRowCancelled(date: day) : day,
      meta: status.detail,
      metaTone: switch (status.tone) {
        CatchBadgeTone.danger => CatchIndexRowTone.danger,
        CatchBadgeTone.warning => CatchIndexRowTone.warning,
        _ => CatchIndexRowTone.neutral,
      },
      badge: CatchIndexRowBadge(label: status.label, tone: status.tone),
      semanticLabel: l10n.paymentsPaymentHistoryScreenLabelPaymentForEventtitle(
        eventTitle: title,
      ),
      onTap: onTap,
      end: CatchRowEnd.value(
        EventFormatters.priceInPaise(
          payment.amount,
          currencyCode: payment.currency,
        ),
      ),
    );
  }
}

/// Where a payment stands: its badge, the badge's tone and, when it needs
/// saying, a line on what happened to the money.
({String label, CatchBadgeTone tone, String? detail}) paymentStatusPresentation(
  Payment payment,
  AppLocalizations l10n,
) {
  final refund = payment.cancellationRefund;
  // There was no booking to cancel, only money to give back.
  if (payment.signUpFailed && refund != null) {
    return switch (refund.state) {
      PaymentCancellationRefundState.reviewRequired => (
        label: l10n.paymentsCancellationRefundReview,
        tone: CatchBadgeTone.danger,
        detail: l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReserved,
      ),
      PaymentCancellationRefundState.pending => (
        label: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
        tone: CatchBadgeTone.warning,
        detail: l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReservedd0a580,
      ),
      PaymentCancellationRefundState.complete => (
        label: l10n.paymentsPaymentHistoryScreenLabelRefunded,
        tone: CatchBadgeTone.neutral,
        detail: l10n.paymentsPaymentHistoryScreenDetailBookingFailedButYour,
      ),
    };
  }
  if (refund != null) {
    final returned = EventFormatters.priceInPaise(
      refund.confirmedAmountMinor,
      currencyCode: payment.currency,
    );
    return switch (refund.state) {
      PaymentCancellationRefundState.reviewRequired => (
        label: l10n.paymentsCancellationRefundReview,
        tone: CatchBadgeTone.danger,
        detail: l10n.paymentsPaymentHistoryScreenDetailYourRefundNeedsAttention,
      ),
      PaymentCancellationRefundState.pending => (
        label: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
        tone: CatchBadgeTone.warning,
        detail: l10n.paymentsCancellationRefundPending(
          amount: EventFormatters.priceInPaise(
            refund.targetAmountMinor - refund.confirmedAmountMinor,
            currencyCode: payment.currency,
          ),
        ),
      ),
      PaymentCancellationRefundState.complete
          when refund.targetAmountMinor == 0 =>
        (
          label: l10n.paymentsCancellationLabel,
          tone: CatchBadgeTone.neutral,
          detail: l10n.paymentsCancellationNoRefund,
        ),
      PaymentCancellationRefundState.complete => (
        label: refund.confirmedAmountMinor == payment.amount
            ? l10n.paymentsPaymentHistoryScreenLabelRefunded
            : l10n.paymentsCancellationPartialRefund,
        tone: CatchBadgeTone.neutral,
        detail: l10n.paymentsCancellationRefundReturned(amount: returned),
      ),
    };
  }
  if (payment.signUpFailed) {
    return switch (payment.status) {
      PaymentStatus.refunded => (
        label: l10n.paymentsPaymentHistoryScreenLabelRefunded,
        tone: CatchBadgeTone.neutral,
        detail: l10n.paymentsPaymentHistoryScreenDetailBookingFailedButYour,
      ),
      PaymentStatus.refundFailed => (
        label: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
        tone: CatchBadgeTone.danger,
        detail: l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReserved,
      ),
      _ => (
        label: l10n.paymentsPaymentHistoryScreenLabelBookingFailed,
        tone: CatchBadgeTone.warning,
        detail: l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReservedd0a580,
      ),
    };
  }

  return switch (payment.status) {
    PaymentStatus.completed => (
      label: l10n.paymentsPaymentHistoryScreenLabelPaid,
      tone: CatchBadgeTone.success,
      detail: null,
    ),
    PaymentStatus.refunded => (
      label: l10n.paymentsPaymentHistoryScreenLabelRefunded,
      tone: CatchBadgeTone.neutral,
      detail: null,
    ),
    PaymentStatus.failed => (
      label: l10n.paymentsPaymentHistoryScreenLabelFailed,
      tone: CatchBadgeTone.danger,
      detail: null,
    ),
    PaymentStatus.refundFailed => (
      label: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
      tone: CatchBadgeTone.danger,
      detail: l10n.paymentsPaymentHistoryScreenDetailYourRefundNeedsAttention,
    ),
    PaymentStatus.pending => (
      label: l10n.paymentsPaymentHistoryScreenLabelPending,
      tone: CatchBadgeTone.warning,
      detail: null,
    ),
  };
}
