import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/payments/domain/payment.dart';

enum PaymentEventTitleStatus { loading, error, ready }

/// Where Payments and refunds is: finding who is signed in or reading the
/// payments, nobody signed in, a read that failed, or the payments.
enum PaymentHistoryStatus { loading, signedOut, error, content }

/// The read Payments and refunds starts again after it failed.
enum PaymentHistoryRetry { session, payments, eventTitles }

/// What Payments and refunds shows, read from who is signed in, their
/// payments and their own cards for the events paid for.
class PaymentHistoryState {
  const PaymentHistoryState({
    required this.status,
    this.history,
    this.error,
    this.retry,
  });

  const PaymentHistoryState.loading()
    : status = PaymentHistoryStatus.loading,
      history = null,
      error = null,
      retry = null;

  const PaymentHistoryState.signedOut()
    : status = PaymentHistoryStatus.signedOut,
      history = null,
      error = null,
      retry = null;

  final PaymentHistoryStatus status;
  final PaymentHistoryViewModel? history;
  final Object? error;
  final PaymentHistoryRetry? retry;
}

class PaymentHistoryViewModel {
  const PaymentHistoryViewModel({
    required this.rows,
    this.eventTitleStatus = PaymentEventTitleStatus.ready,
    this.eventTitleError,
  });

  final List<PaymentHistoryRow> rows;
  final PaymentEventTitleStatus eventTitleStatus;
  final Object? eventTitleError;

  bool get isEmpty => rows.isEmpty;

  /// The payments whose cancellation refund has not reached the guest yet,
  /// which the notice at the top names.
  List<PaymentHistoryRow> get refundsOnTheirWay => [
    for (final row in rows)
      if (row.payment.cancellationRefund?.state ==
          PaymentCancellationRefundState.pending)
        row,
  ];
}

class PaymentHistoryRow {
  const PaymentHistoryRow({required this.payment, this.card});

  final Payment payment;

  /// The guest's own card for the event paid for; null when the event is
  /// gone or its card is still loading.
  final GuestEventCard? card;

  String? get eventTitle => card?.title;
}

PaymentHistoryViewModel buildPaymentHistoryViewModel({
  required List<Payment> payments,
  required Map<String, GuestEventCard> cardsById,
  PaymentEventTitleStatus eventTitleStatus = PaymentEventTitleStatus.ready,
  Object? eventTitleError,
}) {
  return PaymentHistoryViewModel(
    eventTitleStatus: eventTitleStatus,
    eventTitleError: eventTitleError,
    rows: [
      for (final payment in payments)
        PaymentHistoryRow(payment: payment, card: cardsById[payment.eventId]),
    ],
  );
}
