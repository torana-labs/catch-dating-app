import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:flutter/foundation.dart';

/// What a control on Payments and billing asks for, other than a provider
/// connection's own commands ([HostPaymentConnectionAction]).
enum OrganizerPaymentsAction {
  refunds,

  /// The organizer's own transfer address, QR and payment link.
  guestMethods,
  sales,
  retrySales,
  retryBills,
  retryRefunds,
}

/// What a provider's connection card asks for. Every card sends it with its
/// provider to the one connect entry point, which names no provider and
/// picks the provider's own flow (#2955).
enum HostPaymentConnectionAction {
  connect,
  reconnect,
  refresh,
  disconnect,

  /// Read the connection again after the first read failed.
  retry,
}

/// How the app connects a provider's account.
enum HostPaymentConnectPath {
  /// The organizer signs in at the provider and grants access (OAuth);
  /// the app opens the sign-in and reads the result.
  signIn,

  /// The organizer pastes a secret key from their merchant dashboard; the
  /// provider's key connection card runs its own commands.
  secretKey,

  /// The organizer finishes the provider's hosted onboarding in the browser
  /// (Stripe Connect); the app opens the onboarding link and reads the
  /// account again when the organizer comes back.
  onboarding,

  /// The app has no way to connect it yet, so it is not offered.
  none,
}

/// The provider-keyed table of connect paths: the one place that says how
/// each provider of the catalog connects in the app. eSewa has no
/// connection callable yet, so it is not offered.
HostPaymentConnectPath hostPaymentConnectPath(
  CatalogPaymentProvider provider,
) => switch (provider) {
  CatalogPaymentProvider.razorpay => HostPaymentConnectPath.signIn,
  CatalogPaymentProvider.khalti || CatalogPaymentProvider.esewa =>
    hostKeyPaymentProvider(provider) == null
        ? HostPaymentConnectPath.none
        : HostPaymentConnectPath.secretKey,
  CatalogPaymentProvider.stripe => HostPaymentConnectPath.onboarding,
};

/// The providers an organizer pricing in [currency] can connect in the app,
/// best fit first for what their type usually charges for. Empty where the
/// app connects none, so guests pay by the country's other methods.
List<CatalogPaymentProvider> hostConnectableProviders(
  String currency, {
  OrganizerType? organizerType,
}) => [
  for (final provider in organizerProvidersForCurrency(
    currency,
    organizerType: organizerType?.name,
  ))
    if (hostPaymentConnectPath(provider) != HostPaymentConnectPath.none)
      provider,
];

/// The host payment account [provider] is, when the app onboards it.
HostPaymentProvider? hostOnboardedPaymentProvider(
  CatalogPaymentProvider provider,
) => hostPaymentConnectPath(provider) == HostPaymentConnectPath.onboarding
    ? HostPaymentProvider.values.asNameMap()[provider.name]
    : null;

/// The key-based provider [provider] is, when the app can connect it by key.
OrganizerKeyPaymentProvider? hostKeyPaymentProvider(
  CatalogPaymentProvider provider,
) => OrganizerKeyPaymentProvider.values.asNameMap()[provider.name];

/// Payments and billing as plain values: the organizer's payment
/// connections, the Catch bills, and whether the viewer may see money at all.
@immutable
class OrganizerPaymentsState {
  const OrganizerPaymentsState({
    required this.isOwner,
    required this.currencyCode,
    required this.now,
    this.organizerType,
    this.setup,
    this.connectionPending = false,
    this.connectionError,
    this.onboarded,
    this.onboardedPending = false,
    this.onboardedError,
    this.bills,
    this.billsError,
    this.trial,
    this.plan = HostPlanStatus.ticketing,
    this.sales,
    this.salesFailed = false,
    this.refunds,
    this.refundsError,
    this.confirmingRefundId,
    this.collectionMethods,
  });

  /// Only the owner sees money; everyone else sees why not.
  final bool isOwner;
  final String currencyCode;

  /// What kind of organizer this is, which decides the provider to suggest
  /// first; null keeps the catalog's order.
  final OrganizerType? organizerType;

  /// The clock that decides whether a sent bill is overdue.
  final DateTime now;

  /// The organizer's sign-in connection setup, for the provider of the
  /// market whose connect path is [HostPaymentConnectPath.signIn]; null
  /// while it is first read.
  final HostFormPaymentSetup? setup;

  /// A connect, reconnect, refresh or disconnect is running.
  final bool connectionPending;

  /// The last connection read or command failed.
  final Object? connectionError;

  /// Where the organizer's account stands at the provider of the market
  /// whose connect path is [HostPaymentConnectPath.onboarding]; null while
  /// it is first read, or when it could not be read.
  final HostPaymentConnectionState? onboarded;

  /// An onboarding link or a read of that account is running.
  final bool onboardedPending;

  /// The last read of that account, or the last onboarding link, failed.
  final Object? onboardedError;

  /// Newest first; null while they are first read.
  final List<HostOrganizerBill>? bills;
  final Object? billsError;

  /// The free trial, computed by the server; null while read or unreadable.
  final HostTrialStatus? trial;

  /// Ticketing or tools-only, as status; ticketing until read.
  final HostPlanStatus plan;

  /// This month's own sales so far; null while read or unreadable.
  final HostSalesSummary? sales;

  /// The sales could not be read, so the screen shows none.
  final bool salesFailed;

  /// The refunds the organizer owes guests and makes by hand, where the
  /// payment's provider has no refund API; oldest due first, null while
  /// first read or when unreadable.
  final List<OrganizerRefund>? refunds;

  /// The last refunds read or confirm failed.
  final Object? refundsError;

  /// The payment whose refund is being confirmed; null when none is.
  final String? confirmingRefundId;

  /// The ways guests can pay without a provider that the organizer turned
  /// on; null while read or unreadable.
  final OrganizerCollectionMethods? collectionMethods;

  /// The transfer method guests use in the organizer's market, such as UPI:
  /// the one to suggest beside a provider. Null where there is none.
  CatalogTransferRail? get transferRail =>
      onlyTransferRailForCurrency(currencyCode);

  /// The providers the organizer can connect, best fit first; each gets its
  /// own connection card.
  List<CatalogPaymentProvider> get providers =>
      hostConnectableProviders(currencyCode, organizerType: organizerType);

  /// Where [provider]'s connection stands, keyed by provider. Null while a
  /// sign-in or onboarded connection is first read, and for a key-based
  /// provider, whose own card reads it.
  HostPaymentConnectionState? connectionOf(CatalogPaymentProvider provider) =>
      switch (hostPaymentConnectPath(provider)) {
        HostPaymentConnectPath.signIn => setup?.connectionState,
        HostPaymentConnectPath.secretKey || HostPaymentConnectPath.none => null,
        HostPaymentConnectPath.onboarding => onboarded,
      };

  /// The connection that takes payments.
  HostFormPaymentConnection? get readyConnection =>
      setup?.liveConnections.where((item) => item.ready).firstOrNull;

  /// The connection Disconnect ends: the one that takes payments, or else
  /// one still being set up or needing the organizer.
  HostFormPaymentConnection? get liveConnection =>
      readyConnection ?? setup?.liveConnections.firstOrNull;

  /// The bill the spotlight shows: the newest one.
  HostOrganizerBill? get currentBill => bills?.firstOrNull;
}
