import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_payments/domain/payment.dart';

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

  /// Four payments, whose shape the page loads in.
  static final sample = PaymentHistoryViewModel(
    rows: [
      for (var index = 0; index < 4; index += 1)
        PaymentHistoryRow(
          titleLoading: true,
          payment: Payment(
            id: 'sample-$index',
            userId: '',
            orderId: '',
            paymentId: '',
            eventId: '',
            amount: 100000,
            status: PaymentStatus.completed,
            createdAt: DateTime(2026),
          ),
        ),
    ],
  );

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
  const PaymentHistoryRow({
    required this.payment,
    this.card,
    this.titleLoading = false,
  });

  final Payment payment;

  /// The guest's own card for the event paid for; null when the event is
  /// gone or its card is still loading.
  final GuestEventCard? card;

  /// The event's name is still being read, so the row stands as a grey shape
  /// and must not say the event is gone.
  final bool titleLoading;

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
        PaymentHistoryRow(
          payment: payment,
          card: cardsById[payment.eventId],
          titleLoading: eventTitleStatus == PaymentEventTitleStatus.loading,
        ),
    ],
  );
}
