import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/contexts/payments/domain/payment.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_keys.dart';
import 'package:catch_dating_app/payments/presentation/payment_history_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Payments and refunds in board order: a notice for the refunds still on
/// their way, every payment newest first, then how refunds are decided.
/// Each row opens its receipt.
class PaymentHistoryBody extends StatelessWidget {
  const PaymentHistoryBody({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onRetry,
  });

  final PaymentHistoryState state;
  final ValueChanged<PaymentHistoryRow> onOpen;
  final ValueChanged<PaymentHistoryRetry> onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final history = state.history;
    switch (state.status) {
      case PaymentHistoryStatus.loading:
        return const CatchPageBody.screen(
          variant: CatchPageBodyVariant.fixed,
          children: [PaymentHistorySkeleton()],
        );
      case PaymentHistoryStatus.signedOut:
        return CatchPageBody.screen(
          variant: CatchPageBodyVariant.fixed,
          children: [
            CatchEmptyState(
              icon: CatchIcons.locked,
              title: l10n.paymentsPaymentHistoryScreenTitleSignInRequired,
              message: l10n.paymentsPaymentHistoryScreenMessageSignInAgainTo,
            ),
          ],
        );
      case PaymentHistoryStatus.error:
        final retry = state.retry;
        return CatchLocalizedErrorState(
          state.error!,
          context: AppErrorContext.payments,
          onRetry: retry == null ? null : () => onRetry(retry),
        );
      case PaymentHistoryStatus.content:
        break;
    }
    if (history == null || history.isEmpty) {
      return CatchPageBody.screen(
        variant: CatchPageBodyVariant.fixed,
        children: [
          CatchEmptyState(
            icon: CatchIcons.receipt,
            title: l10n.paymentsPaymentHistoryScreenTitleNoPaymentsYet,
            message:
                l10n.paymentsPaymentHistoryScreenMessageEventBookingsAndRefunds,
          ),
        ],
      );
    }
    final refunds = history.refundsOnTheirWay;
    return CatchPageBody.screen(
      variant: CatchPageBodyVariant.fixed,
      children: [
        if (refunds.isNotEmpty) _RefundsNotice(refunds: refunds),
        if (history.eventTitleStatus == PaymentEventTitleStatus.error)
          CatchNotice.inline(
            key: const ValueKey<String>('payment-history-titles-failed'),
            body: l10n.paymentsHistoryEventNamesFailed,
            tone: CatchNoticeTone.warning,
            action: CatchNoticeAction(
              label: l10n.paymentsHistoryRetry,
              onPressed: () => onRetry(PaymentHistoryRetry.eventTitles),
            ),
          ),
        if (history.eventTitleStatus == PaymentEventTitleStatus.loading)
          const PaymentHistorySkeleton()
        else
          CatchSection(
            title: l10n.paymentsHistoryPaidTitle,
            children: [
              for (final row in history.rows)
                PaymentHistoryRowTile(row: row, onTap: () => onOpen(row)),
            ],
          ),
        CatchText(
          l10n.paymentsHistoryRefundPolicyNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}

/// The refunds still being returned: one names its event, several add up.
class _RefundsNotice extends StatelessWidget {
  const _RefundsNotice({required this.refunds});

  final List<PaymentHistoryRow> refunds;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = refunds.first.payment.currency;
    final sameCurrency = refunds.every((r) => r.payment.currency == currency);
    final outstanding = [
      for (final row in refunds)
        if (row.payment.cancellationRefund case final refund?)
          refund.targetAmountMinor - refund.confirmedAmountMinor,
    ];
    final single = refunds.length == 1 || !sameCurrency;
    final first = refunds.first;
    final amount = EventFormatters.priceInPaise(
      single ? outstanding.first : outstanding.fold(0, (a, b) => a + b),
      currencyCode: currency,
    );
    return CatchNotice.inline(
      key: const ValueKey<String>('payment-history-refunds'),
      tone: CatchNoticeTone.warning,
      icon: CatchIcons.refresh,
      title: single
          ? l10n.paymentsHistoryRefundOnItsWay(amount: amount)
          : l10n.paymentsHistoryRefundsOnTheirWay(amount: amount),
      body: single
          ? l10n.paymentsHistoryRefundOnItsWayBody(
              eventTitle:
                  first.eventTitle ??
                  l10n.coreAppErrorMessageVisiblecopyEventUnavailable,
            )
          : l10n.paymentsHistoryRefundsOnTheirWayBody,
    );
  }
}

/// One payment: the event's format colour, its name, the day it ran, what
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
    final title =
        row.eventTitle ?? l10n.coreAppErrorMessageVisiblecopyEventUnavailable;
    final status = paymentStatusPresentation(payment, l10n);
    final day = DateFormat(
      'EEE d MMM',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(card?.startTime ?? payment.createdAt);
    final cancelled = card?.isCancelled ?? false;
    return CatchIndexRow(
      key: PaymentHistoryKeys.paymentTile(payment.id),
      leading: CatchMarker(
        tone: card == null || cancelled
            ? CatchMarkerTone.muted
            : CatchMarkerTone.format,
        format: card == null ? null : catchFormatForActivity(card.activityKind),
      ),
      title: title,
      subtitle: cancelled ? l10n.paymentsHistoryRowCancelled(date: day) : day,
      meta: status.detail,
      metaTone: switch (status.tone) {
        CatchBadgeTone.danger => CatchIndexRowTone.danger,
        CatchBadgeTone.warning => CatchIndexRowTone.warning,
        _ => CatchIndexRowTone.neutral,
      },
      badge: CatchIndexRowBadge(label: status.label, tone: status.tone),
      value: EventFormatters.priceInPaise(
        payment.amount,
        currencyCode: payment.currency,
      ),
      semanticLabel: l10n.paymentsPaymentHistoryScreenLabelPaymentForEventtitle(
        eventTitle: title,
      ),
      density: CatchIndexRowSize.regular,
      onTap: onTap,
    );
  }
}

/// Payments still loading: the section's rows as placeholders.
class PaymentHistorySkeleton extends StatelessWidget {
  const PaymentHistorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchSection(
        title: l10n.paymentsHistoryPaidTitle,
        children: [
          for (var index = 0; index < 4; index++)
            CatchIndexRow(
              title: l10n.paymentsHistoryTitle,
              subtitle: l10n.paymentsPaymentHistoryScreenTitleDate,
              value: l10n.paymentsPaymentHistoryScreenLabelPaid,
              leading: const CatchMarker(tone: CatchMarkerTone.muted),
              density: CatchIndexRowSize.regular,
              onTap: null,
            ),
        ],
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
