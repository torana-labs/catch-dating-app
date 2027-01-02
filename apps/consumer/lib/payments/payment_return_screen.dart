import 'package:catch_consumer_app/payments/payment_confirmation_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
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
/// went wrong. A payment the app can't read says so, and not to pay twice.
/// Every one was paid to an organizer, which the payment history doesn't list,
/// so the way on is the event.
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
      // Reading a payment failed, which says nothing about the payment: a
      // guest who has paid must never be told it failed or asked to pay again.
      // Another guest's or an unknown payment ends here too.
      errorBuilder: (context, e, _, onBoundaryRetry) => CatchErrorScaffold(
        title: context.l10n.paymentsReturnUnreadTitle,
        message: context.l10n.coreAppErrorMessagePaymentUnconfirmed,
        icon: CatchIcons.paymentUnavailable,
        onRetry: onBoundaryRetry,
        retryLabel: context.l10n.coreAppErrorMessagePaymentCheckAgain,
        actions: [
          CatchButton(
            label:
                context.l10n.paymentsPaymentConfirmationScreenLabelBackToEvent,
            variant: CatchButtonVariant.secondary,
            onPressed: () => context.goNamed(
              Routes.eventTeamLinkScreen.name,
              pathParameters: {'eventId': eventId},
            ),
          ),
        ],
      ),
      builder: (_, data) =>
          PaymentConfirmationScreen(data: data, inHistory: false),
    );
  }
}
