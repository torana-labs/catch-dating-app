import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_payments_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Setup step three of three, "Getting paid".
///
/// It follows the providers of the page's market. Where one connects by
/// sign-in (Razorpay in India), it reads that connection through the payouts
/// connection controller, and Connect runs its `connect` (or `reconnect`
/// for a stale connection), which opens the provider's sign-in. Elsewhere it
/// names the market's first provider and where to connect it. Finish and
/// Skip for now both move to Done: payouts can be connected later from
/// Payments and billing.
class HostSetupPaymentsScreen extends ConsumerWidget {
  const HostSetupPaymentsScreen({
    super.key,
    required this.organizerId,
    required this.onFinish,
  });

  final String organizerId;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final currency = currencyCodeForCityName(
      ref.watch(hostSetupControllerProvider).cityId,
    );
    final providers = hostConnectableProviders(currency);
    // A market whose providers the app cannot connect still names one.
    final suggested =
        providers.firstOrNull ?? organizerProvidersForCurrency(currency).first;
    final signIn = providers
        .where(
          (provider) =>
              hostPaymentConnectPath(provider) == HostPaymentConnectPath.signIn,
        )
        .firstOrNull;
    final provider = hostFormPaymentControllerProvider(organizerId);
    final setup = signIn == null
        ? null
        : catchAsyncStateFromAsyncValue(ref.watch(provider));
    final value = setup?.value;
    final status = setup == null
        ? switch (hostPaymentConnectPath(suggested)) {
            HostPaymentConnectPath.secretKey =>
              HostSetupPayoutStatus.connectLater,
            _ => HostSetupPayoutStatus.notInApp,
          }
        : hostSetupPayoutStatus(setup);
    final error = value?.error ?? (value == null ? setup?.error : null);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-setup-payments'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.step,
          title: l10n.hostOnboardingPaymentsTitle,
          step: CatchTopBarStep(
            index: HostSetupState.stepCount,
            total: HostSetupState.stepCount,
            label: l10n.hostOnboardingSetupStep(
              index: HostSetupState.stepCount,
              total: HostSetupState.stepCount,
            ),
          ),
        ),
        body: HostSetupPaymentsBody(
          status: status,
          providerLabel: (signIn ?? suggested).label,
          pending: value?.pending ?? false,
          error: error == null
              ? null
              : appErrorMessage(
                  error,
                  l10n: l10n,
                  context: AppErrorContext.payments,
                ),
          onConnect: () {
            final notifier = ref.read(provider.notifier);
            unawaited(
              status == HostSetupPayoutStatus.needsReconnect
                  ? notifier.reconnect()
                  : notifier.connect(),
            );
          },
        ),
        dock: CatchDock(
          primary: CatchDockAction(
            label: l10n.hostOnboardingPaymentsFinish,
            onPressed: onFinish,
          ),
          secondary: status == HostSetupPayoutStatus.connected
              ? null
              : CatchDockAction(
                  label: l10n.hostOnboardingPaymentsSkip,
                  onPressed: onFinish,
                ),
        ),
      ),
    );
  }
}

/// The payouts step's status from the connection read.
HostSetupPayoutStatus hostSetupPayoutStatus(
  CatchAsyncState<HostFormPaymentSetupState> value,
) {
  final setup = value.value?.setup;
  if (setup == null) {
    return value.hasError
        ? HostSetupPayoutStatus.unavailable
        : HostSetupPayoutStatus.loading;
  }
  if (!setup.available) return HostSetupPayoutStatus.unavailable;
  return switch (setup.connectionState) {
    HostPaymentConnectionState.notConnected =>
      HostSetupPayoutStatus.notConnected,
    HostPaymentConnectionState.connecting => HostSetupPayoutStatus.connecting,
    HostPaymentConnectionState.ready => HostSetupPayoutStatus.connected,
    HostPaymentConnectionState.needsReconnect =>
      HostSetupPayoutStatus.needsReconnect,
  };
}
