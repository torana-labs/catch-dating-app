import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:flutter/foundation.dart';

/// What a control on Payments and billing asks for.
enum OrganizerPaymentsAction {
  connect,
  reconnect,
  refresh,
  disconnect,
  refunds,
  sales,
  retryBills,
  retryConnection,
  retryRefunds,
}

/// Payments and billing as plain values: the Razorpay connection, the
/// Catch bills, and whether the viewer may see money at all.
@immutable
class OrganizerPaymentsState {
  const OrganizerPaymentsState({
    required this.isOwner,
    required this.currencyCode,
    required this.now,
    this.setup,
    this.connectionPending = false,
    this.connectionError,
    this.bills,
    this.billsError,
    this.trial,
    this.plan = HostPlanStatus.ticketing,
    this.sales,
    this.keyProviders = const [],
    this.offersRazorpay = true,
    this.refunds,
    this.refundsError,
    this.confirmingRefundId,
  });

  /// Only the owner sees money; everyone else sees why not.
  final bool isOwner;
  final String currencyCode;

  /// The clock that decides whether a sent bill is overdue.
  final DateTime now;

  /// The organizer's Razorpay setup; null while it is first read.
  final HostFormPaymentSetup? setup;

  /// A connect, reconnect, refresh or disconnect is running.
  final bool connectionPending;

  /// The last connection read or command failed.
  final Object? connectionError;

  /// Newest first; null while they are first read.
  final List<HostOrganizerBill>? bills;
  final Object? billsError;

  /// The free trial, computed by the server; null while read or unreadable.
  final HostTrialStatus? trial;

  /// Ticketing or tools-only, as status; ticketing until read.
  final HostPlanStatus plan;

  /// This month's own sales so far; null while read or unreadable.
  final HostSalesSummary? sales;

  /// The key-based providers (Khalti in Nepal) the organizer's market
  /// offers; each gets its own connection section.
  final List<OrganizerKeyPaymentProvider> keyProviders;

  /// Whether Razorpay serves the organizer's market. Outside it the screen
  /// shows no Razorpay tile and no Razorpay setup row.
  final bool offersRazorpay;

  /// The refunds the organizer owes guests and makes by hand, where the
  /// payment's provider has no refund API; oldest due first, null while
  /// first read or when unreadable.
  final List<OrganizerRefund>? refunds;

  /// The last refunds read or confirm failed.
  final Object? refundsError;

  /// The payment whose refund is being confirmed; null when none is.
  final String? confirmingRefundId;

  HostRazorpayConnectionState? get connection => setup?.razorpayConnectionState;

  /// The live connection that takes payments, for Disconnect.
  HostFormPaymentConnection? get readyConnection =>
      setup?.liveConnections.where((item) => item.ready).firstOrNull;

  /// The bill the spotlight shows: the newest one.
  HostOrganizerBill? get currentBill => bills?.firstOrNull;
}
