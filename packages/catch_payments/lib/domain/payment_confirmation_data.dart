import 'package:catch_payments/domain/payment.dart';

/// What became of a payment to an organizer that gave no place, or no longer
/// does.
enum PaymentReturnOutcome { refundPending, refunded, noRefund, needsReview }

/// Data carried from a payment attempt to the confirmation screen.
class PaymentConfirmationData {
  const PaymentConfirmationData({
    required this.paymentId,
    required this.orderId,
    required this.amountInPaise,
    required this.currency,
    required this.eventId,
    this.provider = '',
    this.status = PaymentStatus.completed,
    this.checkoutUrl,
    this.returnOutcome,
  });

  final String paymentId;
  final String orderId;
  final int amountInPaise;
  final String currency;
  final String eventId;

  /// The payments catalog id of the provider, or empty when it is not known.
  final String provider;
  final PaymentStatus status;

  /// The page to finish paying on, saved only by a booking checkout that
  /// opens outside the app. A ledger payment never has one here.
  final Uri? checkoutUrl;

  /// Set when a payment return link finds money that was given back, kept or
  /// is being looked at.
  final PaymentReturnOutcome? returnOutcome;

  bool get isPendingExternalCheckout =>
      checkoutUrl != null && status == PaymentStatus.pending;
}
