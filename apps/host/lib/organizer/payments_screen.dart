import 'dart:async';

import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_host_app/presentation/payments/host_key_connection_section.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Payments and billing for one organizer. It reads the Razorpay connection,
/// the Catch bills, the plan and the refunds to make by hand, owners only, and
/// runs the existing connection commands (the OAuth flow stays as it is) and
/// the refund confirm. Catch's prices, paying bills and choosing plans are on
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
    Future<void> act(
      BuildContext context,
      Organizer organizer,
      OrganizerPaymentsState state,
      OrganizerPaymentsAction action,
    ) async {
      final connection = hostFormPaymentControllerProvider(organizer.id);
      switch (action) {
        case OrganizerPaymentsAction.connect:
          await ref.read(connection.notifier).connect();
        case OrganizerPaymentsAction.reconnect:
          await ref.read(connection.notifier).reconnect();
        case OrganizerPaymentsAction.refresh:
          await ref.read(connection.notifier).refresh();
        case OrganizerPaymentsAction.retryConnection:
          ref.invalidate(connection);
        case OrganizerPaymentsAction.retryRefunds:
          retryRefunds(organizer.id);
        case OrganizerPaymentsAction.retryBills:
          ref.read(hostOrganizerReadActionsProvider).retryBills(organizer.id);
        case OrganizerPaymentsAction.disconnect:
          final ready = state.readyConnection;
          if (ready == null) return;
          final l10n = context.l10n;
          final confirmed = await showCatchAdaptiveDialog<bool>(
            context: context,
            title: l10n.hostOrganizerRazorpayDisconnectTitle,
            message: l10n.hostOrganizerRazorpayDisconnectBody,
            actions: [
              CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
              CatchDialogAction(
                label: l10n.hostOrganizerRazorpayDisconnect,
                value: true,
                isDestructive: true,
              ),
            ],
          );
          if (confirmed != true) return;
          await ref.read(connection.notifier).disconnect(ready.connectionId);
        case OrganizerPaymentsAction.sales:
          await context.pushNamed<void>(
            Routes.hostOrganizerSalesScreen.name,
            queryParameters: {'organizerId': organizer.id},
          );
        case OrganizerPaymentsAction.refunds:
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
      final connection = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostFormPaymentControllerProvider(organizer.id)),
            )
          : null;
      final bills = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(hostOrganizerBillsProvider(organizer.id)),
            )
          : null;
      final trial = isOwner
          ? ref.watch(hostOrganizerBillingStatusProvider(organizer.id)).value
          : null;
      final sales = isOwner
          ? ref
                .watch(
                  hostSalesSummaryProvider(
                    organizerId: organizer.id,
                    month: HostSalesMonth.of(now ?? DateTime.now()),
                  ),
                )
                .value
          : null;
      final refunds = isOwner
          ? catchAsyncStateFromAsyncValue(
              ref.watch(organizerRefundsControllerProvider(organizer.id)),
            )
          : null;
      final refundsState = refunds?.value;
      final setupState = connection?.value;
      final country = countryIsoCodeForCityName(organizer.location);
      final state = OrganizerPaymentsState(
        isOwner: isOwner,
        currencyCode: currencyCodeForCityName(organizer.location),
        now: now ?? DateTime.now(),
        setup: setupState?.setup,
        connectionPending: setupState?.pending ?? false,
        connectionError: setupState?.error ?? connection?.error,
        bills: bills?.value,
        billsError: bills?.error,
        trial: trial?.trial,
        plan: trial?.plan ?? HostPlanStatus.ticketing,
        sales: sales,
        keyProviders: OrganizerKeyPaymentProvider.forCountry(country),
        offersRazorpay: offersProvider(
          country,
          CatalogPaymentProvider.razorpay,
        ),
        refunds: refundsState?.refunds,
        refundsError: refundsState?.error ?? refunds?.error,
        confirmingRefundId: refundsState?.confirmingPaymentId,
      );
      // Route's Catch-collected payout (KYC) card stays hidden: its
      // organizerHostClaims precondition fails for new hosts, and the payout
      // flow it serves is not pursued (#1125). The backend is kept.
      body = OrganizerPaymentsBody(
        state: state,
        onAction: (action) => unawaited(act(context, organizer, state, action)),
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
