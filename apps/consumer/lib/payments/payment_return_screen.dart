import 'package:catch_consumer_app/payments/payment_confirmation_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's payment return address, where a provider's hosted page
/// returns a guest who paid in the app:
/// `/app/booking/<eventId>?payment=<paymentId>`. Only the app's own
/// checkouts use it, so the website's `/booking/` links stay in the browser.
/// The payment is rebuilt from our id alone, so the link works with the app
/// cold, and the guest sees the ticket, the checkout still waiting, or what
/// went wrong. A link without a valid payment id says it is not valid.
class PaymentReturnScreen extends ConsumerWidget {
  const PaymentReturnScreen({
    super.key,
    required this.eventId,
    required this.paymentId,
  });

  final String eventId;

  /// The ledger id the link carries; empty when it carries none.
  final String paymentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payment = paymentReturnProvider(
      eventId: eventId,
      paymentId: paymentId,
    );
    return CatchAsyncBoundary<PaymentConfirmationData>(
      value: ref.watch(payment),
      onRetry: () => ref.invalidate(payment),
      // The repository bounds its own wait: a few status reads, or the
      // running attempt's deadline.
      initialLoadTimeout: null,
      loadingBuilder: (_) => const PaymentConfirmationLoadingScreen(),
      // Another guest's or an unknown payment fails on the server, so the
      // guest sees why instead of a stranger's payment.
      errorBuilder: (context, e, _, onBoundaryRetry) =>
          CatchLocalizedErrorScaffold(
            e,
            context: AppErrorContext.payments,
            onRetry: onBoundaryRetry,
            actions: [
              CatchButton(
                label: context
                    .l10n
                    .paymentsPaymentConfirmationScreenLabelViewPaymentHistory,
                variant: CatchButtonVariant.secondary,
                onPressed: () =>
                    context.goNamed(Routes.paymentHistoryScreen.name),
              ),
            ],
          ),
      builder: (_, data) => PaymentConfirmationScreen(data: data),
    );
  }
}
