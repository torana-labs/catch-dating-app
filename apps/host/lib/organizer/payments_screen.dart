import 'dart:async';

import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_section.dart';
import 'package:catch_host_app/organizer/payments/host_onboarded_connection_controller.dart';
import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Payments and billing for one organizer. It reads the payment connection
/// of each provider the market offers, the Catch bills, the plan and the
/// refunds to make by hand, owners only, and runs the connection commands
/// through one connect entry point keyed by provider (the OAuth flow stays
/// as it is, and a hosted-onboarding provider opens its onboarding link)
/// and the refund confirm. Catch's prices, paying bills and choosing plans are on
/// the web, never in the app.
class OrganizerPaymentsScreen extends ConsumerWidget {
  const OrganizerPaymentsScreen({
    super.key,
    required this.organizerId,
    this.now,
  });

  final String organizerId;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A retry of the refunds read owner after it failed to load.
    void retryRefunds(String organizerId) =>
        ref.invalidate(organizerRefundsControllerProvider(organizerId));
    // The sign-in provider's commands, through its connection controller.
    Future<void> signIn(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsState state,
      HostPaymentConnectionAction action,
    ) async {
      final connection = hostFormPaymentControllerProvider(organizer.id);
      switch (action) {
        case HostPaymentConnectionAction.connect:
          await ref.read(connection.notifier).connect();
        case HostPaymentConnectionAction.reconnect:
          await ref.read(connection.notifier).reconnect();
        case HostPaymentConnectionAction.refresh:
          await ref.read(connection.notifier).refresh();
        case HostPaymentConnectionAction.retry:
          ref.invalidate(connection);
        case HostPaymentConnectionAction.disconnect:
          final live = state.liveConnection;
          if (live == null) return;
          final l10n = context.l10n;
          final confirmed = await showCatchAdaptiveDialog<bool>(
            context: context,
            title: l10n.hostOrganizerPaymentAccountDisconnectTitle(
              providerLabel: signInPaymentProvider.label,
            ),
            message: l10n.hostOrganizerPaymentAccountDisconnectBody,
            actions: [
              CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
              CatchDialogAction(
                label: l10n.hostOrganizerPaymentAccountDisconnect,
                value: true,
                isDestructive: true,
              ),
            ],
          );
          if (confirmed != true) return;
          await ref.read(connection.notifier).disconnect(live.connectionId);
      }
    }

    // The hosted-onboarding provider's commands, through its connection
    // controller: Connect and Reconnect open or resume onboarding.
    Future<void> onboard(
      Organizer organizer,
      CatalogPaymentProvider provider,
      HostPaymentConnectionAction action,
    ) async {
      final account = hostOnboardedPaymentProvider(provider);
      if (account == null) return;
      final connection = hostOnboardedConnectionControllerProvider(
        organizer.id,
        account,
      );
      switch (action) {
        case HostPaymentConnectionAction.connect ||
            HostPaymentConnectionAction.reconnect:
          await ref
              .read(connection.notifier)
              .connect(
                country: countryIsoCodeForCityName(organizer.location),
                currency: currencyCodeForCityName(organizer.location),
              );
        case HostPaymentConnectionAction.refresh:
          await ref.read(connection.notifier).refresh();
        case HostPaymentConnectionAction.retry:
          ref.invalidate(connection);
        case HostPaymentConnectionAction.disconnect:
          return;
      }
    }

    // The connect entry point (#2955): every card's command arrives here
    // with its provider and goes to that provider's own flow. A key-based
    // provider's card runs its own commands, and a provider the app cannot
    // connect yet sends none.
    Future<void> connectAccount(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsState state,
      CatalogPaymentProvider provider,
      HostPaymentConnectionAction action,
    ) async {
      switch (hostPaymentConnectPath(provider)) {
        case HostPaymentConnectPath.signIn:
          await signIn(context, organizer, state, action);
        case HostPaymentConnectPath.onboarding:
          await onboard(organizer, provider, action);
        case HostPaymentConnectPath.secretKey || HostPaymentConnectPath.none:
          return;
      }
    }

    HostSalesSummaryProvider salesProvider(String organizerId) =>
        hostSalesSummaryProvider(
          organizerId: organizerId,
          month: HostSalesMonth.of(now ?? DateTime.now()),
        );

    Future<void> act(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsAction action,
    ) async {
      switch (action) {
        case OrganizerPaymentsAction.retryRefunds:
          retryRefunds(organizer.id);
        case OrganizerPaymentsAction.retryBills:
          ref.read(hostOrganizerReadActionsProvider).retryBills(organizer.id);
        case OrganizerPaymentsAction.retrySales:
          ref.invalidate(salesProvider(organizer.id));
        case OrganizerPaymentsAction.sales:
          await context.pushNamed<void>(
            Routes.hostOrganizerSalesScreen.name,
            queryParameters: {'organizerId': organizer.id},
          );
        case OrganizerPaymentsAction.refunds ||
            OrganizerPaymentsAction.guestMethods:
          await context.pushNamed<void>(
            Routes.hostOrganizerEventDefaultsScreen.name,
            queryParameters: {'organizerId': organizer.id},
          );
      }
    }

    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final Widget body;
    if (scope == null || organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      final isOwner = scope.isOwner;
      final currencyCode = currencyCodeForCityName(organizer.location);
      // Only a market with a sign-in provider reads the sign-in connection.
      final signsIn = hostConnectableProviders(currencyCode).any(
        (provider) =>
            hostPaymentConnectPath(provider) == HostPaymentConnectPath.signIn,
      );
      final connection = isOwner && signsIn
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostFormPaymentControllerProvider(organizer.id)),
            )
          : null;
      // Only a market with a hosted-onboarding provider reads that account.
      final onboardedProvider = hostConnectableProviders(
        currencyCode,
      ).map(hostOnboardedPaymentProvider).nonNulls.firstOrNull;
      final onboarded = isOwner && onboardedProvider != null
          ? catchAsyncStateFromAsyncValue(
              ref.watch(
                hostOnboardedConnectionControllerProvider(
                  organizer.id,
                  onboardedProvider,
                ),
              ),
            )
          : null;
      final onboardedState = onboarded?.value;
      final bills = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostOrganizerBillsProvider(organizer.id)),
            )
          : null;
      final trial = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostOrganizerBillingStatusProvider(organizer.id)),
            ).value
          : null;
      final sales = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(salesProvider(organizer.id)),
            )
          : null;
      final refunds = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(organizerRefundsControllerProvider(organizer.id)),
            )
          : null;
      final refundsState = refunds?.value;
      final methods = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(managerEventSetupDefaultsViewProvider(organizer.id)),
            ).value?.collectionMethods
          : null;
      final setupState = connection?.value;
      final state = OrganizerPaymentsState(
        isOwner: isOwner,
        currencyCode: currencyCode,
        organizerType: organizer.organizerType,
        now: now ?? DateTime.now(),
        setup: setupState?.setup,
        connectionPending: setupState?.pending ?? false,
        connectionError: setupState?.error ?? connection?.error,
        onboarded: onboardedState?.connectionState,
        onboardedPending: onboardedState?.pending ?? false,
        onboardedError: onboardedState?.error ?? onboarded?.error,
        bills: bills?.value,
        billsError: bills?.error,
        trial: trial?.trial,
        plan: trial?.plan ?? HostPlanStatus.ticketing,
        sales: sales?.value,
        salesFailed: sales?.hasError ?? false,
        refunds: refundsState?.refunds,
        refundsError: refundsState?.error ?? refunds?.error,
        confirmingRefundId: refundsState?.confirmingPaymentId,
        collectionMethods: methods,
      );
      // Route's Catch-collected payout (KYC) card stays hidden: its
      // organizerHostClaims precondition fails for new hosts, and the payout
      // flow it serves is not pursued (#1125). The backend is kept.
      body = OrganizerPaymentsBody(
        state: state,
        onAction: (action) => unawaited(act(context, organizer, action)),
        onConnection: (provider, action) => unawaited(
          connectAccount(context, organizer, state, provider, action),
        ),
        onConfirmRefund: (refund) => unawaited(
          ref
              .read(organizerRefundsControllerProvider(organizer.id).notifier)
              .confirm(refund),
        ),
        keyConnection: (provider) => HostKeyConnectionCard(
          organizerId: organizer.id,
          provider: provider,
        ),
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-payments-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerPaymentsTitle,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: body,
      ),
    );
  }
}
