import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'payment_return_view_model.g.dart';

/// The payment a return link names, as the server has it now. The link
/// carries only our ledger id, so this works with the app cold, and one
/// read per link serves however often the platform delivers it. While this
/// app's own attempt for the payment is still running, the repository waits
/// for that attempt instead of asking the server again.
@riverpod
Future<PaymentConfirmationData> paymentReturn(
  Ref ref, {
  required String eventId,
  required String paymentId,
}) async {
  final payment = await ref
      .watch(paymentRepositoryProvider)
      .organizerPaymentReturn(eventId: eventId, paymentId: paymentId);
  if (payment.status == PaymentStatus.completed) {
    // The event page leaves this payment's outcome to this screen.
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.eventBooked,
          parameters: {AnalyticsParameters.eventId: eventId},
        );
  }
  return payment;
}
