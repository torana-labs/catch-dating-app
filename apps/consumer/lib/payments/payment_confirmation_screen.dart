import 'dart:async';

import 'package:catch_consumer_app/payments/payment_confirmation_controller.dart';
import 'package:catch_consumer_app/payments/payment_confirmation_keys.dart';
import 'package:catch_consumer_app/payments/payment_confirmation_loading_screen.dart';
import 'package:catch_consumer_app/payments/payment_history_body.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/attendee_event_share_controller.dart';
import 'package:catch_pages/event/event_joined_celebration_screen.dart';
import 'package:catch_pages/event/event_share_card.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_data_failed.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:catch_consumer_app/payments/payment_confirmation_loading_screen.dart';

class PaymentConfirmationScreen extends ConsumerWidget {
  const PaymentConfirmationScreen({
    super.key,
    required this.data,
    this.inHistory = true,
  });

  final PaymentConfirmationData data;

  /// Whether the payment history lists this payment. It lists what was paid
  /// to us, not what an organizer was paid.
  final bool inHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(watchEventProvider(data.eventId));

    return CatchAsyncBoundary<Event?>(
      value: eventAsync,
      onRetry: () => ref.invalidate(watchEventProvider(data.eventId)),
      loadingBuilder: (_) => const PaymentConfirmationLoadingScreen(),
      errorBuilder: (context, error, _, onRetry) =>
          PaymentConfirmationLoadingScreen(
            data: catchDataFailed(
              context,
              error,
              failed: context.l10n.paymentsBookingFailedToLoad,
              errorContext: AppErrorContext.event,
              onRetry: onRetry,
            ),
          ),
      builder: (context, event) {
        if (event == null) {
          // Nothing failed: the event is not there any more.
          return PaymentConfirmationLoadingScreen(
            data: CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.eventUnavailable,
                title: context
                    .l10n
                    .paymentsPaymentConfirmationScreenTitleEventNotFound,
                message: context
                    .l10n
                    .paymentsPaymentConfirmationScreenMessageThisEventIsNo,
                actions: [
                  if (inHistory)
                    CatchButton(
                      label: context
                          .l10n
                          .paymentsPaymentConfirmationScreenLabelViewPaymentHistory,
                      onPressed: () =>
                          context.goNamed(Routes.paymentHistoryScreen.name),
                    )
                  else
                    CatchButton(
                      label: context
                          .l10n
                          .eventsEventJoinedCelebrationScreenLabelBackToHome,
                      onPressed: () =>
                          context.goNamed(Routes.dashboardScreen.name),
                    ),
                ],
              ),
            ),
          );
        }
        if (data.isPendingExternalCheckout) {
          return PaymentPendingBody(data: data, event: event);
        }
        // A payment return link carries the ledger's own status, which can
        // be waiting, failed or cancelled as well as paid.
        if (data.status != PaymentStatus.completed) {
          return PaymentPendingCheckoutBody(
            data: data,
            outcome: _returnOutcomeCopy(context.l10n, data.returnOutcome),
            event: event,
            failed:
                data.status == PaymentStatus.failed ||
                data.status == PaymentStatus.refundFailed,
            cancelled: data.status == PaymentStatus.refunded,
            providerLabel: _providerLabel(data.provider),
            onViewPaymentHistory: inHistory
                ? () => context.goNamed(Routes.paymentHistoryScreen.name)
                : null,
            onBackToEvent: () => context.goNamed(
              Routes.eventDetailScreen.name,
              pathParameters: {
                'organizerId': event.organizerId,
                'eventId': event.id,
              },
              extra: event,
            ),
          );
        }
        return PaymentConfirmedBody(data: data, event: event);
      },
    );
  }
}

class PaymentPendingBody extends ConsumerWidget {
  const PaymentPendingBody({
    super.key,
    required this.data,
    required this.event,
  });

  final PaymentConfirmationData data;
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentAsync = ref.watch(watchPaymentProvider(data.paymentId));
    final payment = catchAsyncStateFromAsyncValue(paymentAsync).value;
    if (payment != null &&
        payment.status == PaymentStatus.completed &&
        !payment.signUpFailed &&
        payment.cancellationRefund == null) {
      return PaymentConfirmedBody(
        data: PaymentConfirmationData(
          paymentId: payment.paymentId,
          orderId: payment.orderId,
          amountInPaise: payment.amount,
          currency: payment.currency,
          eventId: payment.eventId,
          provider: data.provider,
          checkoutUrl: data.checkoutUrl,
        ),
        event: event,
      );
    }

    // A booking that never went through was not canceled either.
    final bookingFailed = payment != null && payment.signUpFailed;
    final cancelled =
        !bookingFailed &&
        (payment?.cancellationRefund != null ||
            payment?.status == PaymentStatus.refunded);
    final failed =
        payment?.status == PaymentStatus.failed ||
        payment?.signUpFailed == true;
    final controller = ref.watch(paymentConfirmationControllerProvider);
    return PaymentPendingCheckoutBody(
      data: data,
      event: event,
      failed: failed,
      cancelled: cancelled,
      outcome: bookingFailed ? _bookingFailedCopy(payment, context.l10n) : null,
      providerLabel: _providerLabel(data.provider),
      onOpenCheckout: cancelled || bookingFailed || data.checkoutUrl == null
          ? null
          : () => unawaited(controller.openCheckout(data.checkoutUrl!)),
      onViewPaymentHistory: () =>
          context.goNamed(Routes.paymentHistoryScreen.name),
      onBackToEvent: () => context.goNamed(
        Routes.eventDetailScreen.name,
        pathParameters: {'organizerId': event.organizerId, 'eventId': event.id},
        extra: event,
      ),
    );
  }
}

/// A paid booking whose checkout has not finished: what is waiting, the
/// amount and its state, then the way back into checkout.
class PaymentPendingCheckoutBody extends StatelessWidget {
  const PaymentPendingCheckoutBody({
    super.key,
    required this.data,
    required this.event,
    required this.failed,
    this.cancelled = false,
    this.outcome,
    required this.providerLabel,
    this.onViewPaymentHistory,
    required this.onBackToEvent,
    this.onOpenCheckout,
  });

  final PaymentConfirmationData data;
  final Event event;
  final bool failed;
  final bool cancelled;

  /// What became of the money when there is no checkout left to finish. It
  /// replaces the words of [failed] and [cancelled].
  final PaymentOutcomeCopy? outcome;
  final String providerLabel;
  final VoidCallback? onOpenCheckout;

  /// Null for a payment the history doesn't list; the way back to the event
  /// takes its place.
  final VoidCallback? onViewPaymentHistory;
  final VoidCallback onBackToEvent;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final outcome = this.outcome;
    final title = outcome != null
        ? outcome.title
        : cancelled
        ? l10n.paymentsCancellationLabel
        : failed
        ? l10n.paymentsPaymentConfirmationScreenTitlePaymentNotCompleted
        : l10n.paymentsPaymentConfirmationScreenTitleCheckoutIsWaiting;
    final message = outcome != null
        ? outcome.message
        : cancelled
        ? l10n.paymentsCancellationCheckoutMessage
        : failed
        ? onViewPaymentHistory == null
              ? l10n.paymentsPaymentConfirmationScreenMessageOrganizerPaymentUnfinished(
                  providerLabel: providerLabel,
                )
              : l10n.paymentsPaymentConfirmationScreenMessageProviderlabelDidNotComplete(
                  providerLabel: providerLabel,
                )
        : l10n.paymentsPaymentConfirmationScreenMessageFinishPaymentInProviderlabel(
            providerLabel: providerLabel,
            providerLabel2: providerLabel,
          );
    final onOpenCheckout = cancelled || outcome != null
        ? null
        : this.onOpenCheckout;
    final checkoutLabel = failed
        ? l10n.paymentsPaymentConfirmationScreenLabelTryProviderlabelAgain(
            providerLabel: providerLabel,
          )
        : l10n.paymentsPaymentConfirmationScreenLabelOpenProviderlabelCheckout(
            providerLabel: providerLabel,
          );
    final otherAction = onViewPaymentHistory == null
        ? CatchDockAction(
            label: l10n.paymentsPaymentConfirmationScreenLabelBackToEvent,
            onPressed: onBackToEvent,
          )
        : CatchDockAction(
            label:
                l10n.paymentsPaymentConfirmationScreenLabelViewPaymentHistory,
            onPressed: onViewPaymentHistory,
          );
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: event.title,
          back: CatchTopBarBack(
            label: l10n.paymentsPaymentConfirmationScreenLabelBackToEvent,
            onPressed: onBackToEvent,
          ),
        ),
        body: CatchPageBody.sections(lane: CatchPageBodySize.reading, [
          CatchStack(
            children: [
              CatchText(title, variant: CatchTextVariant.pageTitle),
              if (message != null)
                CatchText(message, tone: CatchTextTone.secondary),
            ],
          ),
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.eventsEventJoinedCelebrationScreenLabelWhen,
                value: '${event.longDateLabel} · ${event.timeRangeLabel}',
              ),
              CatchFactRow(
                label: l10n.eventsEventJoinedCelebrationScreenLabelWhere,
                value: event.locationName,
              ),
              CatchFactRow(
                label: l10n.paymentsPendingCheckoutAmount,
                value: EventFormatters.priceInPaise(
                  data.amountInPaise,
                  currencyCode: data.currency,
                ),
              ),
            ],
          ),
        ]),
        dock: onOpenCheckout == null
            ? CatchDock(primary: otherAction)
            : CatchDock(
                primary: CatchDockAction(
                  label: checkoutLabel,
                  icon: CatchIcons.openExternal,
                  onPressed: onOpenCheckout,
                ),
                secondary: otherAction,
              ),
      ),
    );
  }
}

/// What became of a payment that gave no place. [message] is null when the
/// title says it all.
typedef PaymentOutcomeCopy = ({String title, String? message});

PaymentOutcomeCopy? _returnOutcomeCopy(
  AppLocalizations l10n,
  PaymentReturnOutcome? outcome,
) => switch (outcome) {
  PaymentReturnOutcome.refundPending => (
    title: l10n.paymentsPaymentHistoryScreenLabelRefundPending,
    message: l10n.paymentsPaymentHistoryScreenDetailNoSpotWasReservedd0a580,
  ),
  PaymentReturnOutcome.refunded => (
    title: l10n.paymentsPaymentHistoryScreenLabelRefunded,
    message: null,
  ),
  PaymentReturnOutcome.noRefund => (
    title: l10n.paymentsCancellationLabel,
    message: l10n.paymentsCancellationNoRefund,
  ),
  PaymentReturnOutcome.needsReview => (
    title: l10n.coreAppErrorMessageVisiblecopyPaymentVerificationFailed,
    message: l10n.coreAppErrorMessageVisiblecopyPaymentCouldNotBe,
  ),
  null => null,
};

PaymentOutcomeCopy _bookingFailedCopy(Payment payment, AppLocalizations l10n) {
  final state = paymentStatusPresentation(payment, l10n);
  return (
    title: l10n.paymentsPaymentHistoryScreenLabelBookingFailed,
    message: state.detail,
  );
}

/// The provider's brand name from the payments catalog, or a neutral word
/// when the app does not know the provider.
String _providerLabel(String provider) =>
    CatalogPaymentProvider.values.asNameMap()[provider]?.label ?? 'Checkout';

class PaymentConfirmedBody extends ConsumerWidget {
  const PaymentConfirmedBody({
    super.key,
    required this.data,
    required this.event,
  });

  final PaymentConfirmationData data;
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizerAsync = ref.watch(watchOrganizerProvider(event.organizerId));
    final organizerName = catchAsyncStateFromAsyncValue(
      organizerAsync,
    ).value?.name;
    final controller = ref.watch(paymentConfirmationControllerProvider);
    final share = ref.watch(externalShareControllerProvider);

    return PaymentConfirmationBody(
      data: data,
      event: event,
      organizerName: organizerName,
      onAddToCalendar: () => unawaited(controller.addToCalendar(event)),
      onOpenDirections: () => unawaited(controller.openDirections(event)),
      onInviteFriend: () => unawaited(
        showTrackedAttendeeEventShareCardSheet(
          context,
          event: event,
          share: share,
          actions: ref.read(attendeeEventShareActionsProvider),
        ),
      ),
      onViewEvent: () => context.goNamed(
        Routes.eventDetailScreen.name,
        pathParameters: {'organizerId': event.organizerId, 'eventId': event.id},
        extra: event,
      ),
      onBackHome: () => context.goNamed(Routes.dashboardScreen.name),
    );
  }
}

/// A paid booking that went through: the guest's ticket with what was paid.
class PaymentConfirmationBody extends StatelessWidget {
  const PaymentConfirmationBody({
    super.key,
    required this.data,
    required this.event,
    required this.onAddToCalendar,
    required this.onOpenDirections,
    required this.onInviteFriend,
    required this.onViewEvent,
    required this.onBackHome,
    this.organizerName,
  });

  final PaymentConfirmationData data;
  final Event event;
  final String? organizerName;
  final VoidCallback onAddToCalendar;
  final VoidCallback onOpenDirections;
  final VoidCallback onInviteFriend;
  final VoidCallback onViewEvent;
  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    return EventJoinedCelebrationScreen(
      event: event,
      organizerName: organizerName,
      paymentData: data,
      onAddToCalendar: onAddToCalendar,
      onOpenDirections: onOpenDirections,
      onInviteFriend: onInviteFriend,
      backHomeKey: PaymentConfirmationKeys.backHome,
      onViewEvent: onViewEvent,
      onBackHome: onBackHome,
    );
  }
}
