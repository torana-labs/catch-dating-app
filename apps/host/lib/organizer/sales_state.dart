import 'package:catch_kernel/country_markets.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// What a control on Sales asks for.
enum HostSalesAction {
  previousMonth,
  nextMonth,
  showAll,
  showRefunds,
  showMore,
  retry,
  retryRefunds,
}

/// Sales as plain values: one month's totals, the months before it, and the
/// month's payments, for whoever may see sales.
@immutable
class HostSalesState {
  const HostSalesState({
    required this.currencyCode,
    required this.month,
    required this.currentMonth,
    required this.filter,
    this.summary,
    this.history = const [],
    this.historyLeavesOut = false,
    this.otherSales = const [],
    this.memberships,
    this.page,
    this.error,
    this.refunds,
    this.refundsError,
    this.confirmingRefundId,
    this.now,
    this.hasSales,
    this.isOwner = true,
    this.ownerName = '',
  });

  /// What [summary] and [history] are in: the market's currency, or the one
  /// the month sold in when it sold nothing in the market's.
  final String currencyCode;

  /// The month on screen.
  final HostSalesMonth month;

  /// The India-time month now: the latest one Sales can show.
  final HostSalesMonth currentMonth;
  final HostSalesFilter filter;

  /// The month's totals; null while they are first read.
  final HostSalesSummary? summary;

  /// Up to six months ending with [month], oldest first; a month still
  /// being read is null.
  final List<HostSalesSummary?> history;

  /// Those months sold in another currency too, which [history] leaves out.
  final bool historyLeavesOut;

  /// The month's totals in currencies other than [currencyCode].
  final List<HostSalesSummary> otherSales;

  /// What members paid in the month, one total per currency, apart from the
  /// sales above; null while first read.
  final List<HostMembershipSales>? memberships;

  /// The month's payments, newest first; null while first read.
  final HostSalesPage? page;

  /// The last read failed.
  final Object? error;

  /// The refunds the organizer still makes by hand, oldest due first;
  /// null while first read and when they can't be read.
  final List<OrganizerRefund>? refunds;

  /// The last refunds read or confirm failed.
  final Object? refundsError;

  /// The payment whose refund is being recorded; null when none is.
  final String? confirmingRefundId;

  /// The clock a refund's wait is counted to.
  final DateTime? now;

  /// Whether anything was ever sold; null while unread or not asked, which
  /// is whenever the months on screen already hold a sale.
  final bool? hasSales;

  /// Only the owner makes refunds; a host who sees sales reads them.
  final bool isOwner;

  /// Who a host is told makes the refunds.
  final String ownerName;

  /// Nothing in the months on screen, so whether anything was ever sold is
  /// worth asking.
  bool get quiet =>
      error == null &&
      (page?.sales.isEmpty ?? false) &&
      (memberships?.isEmpty ?? false) &&
      history.every((item) => item != null && item.paymentCount == 0);

  /// Before the first paid booking there is nothing to add up.
  bool get nothingYet => quiet && hasSales == false;

  /// The read failed and nothing of the month is here to show.
  bool get unread =>
      error != null &&
      summary == null &&
      page == null &&
      history.every((item) => item == null) &&
      (memberships?.isEmpty ?? true);

  bool get isCurrentMonth => month == currentMonth;
  bool get canGoNext => month.compareTo(currentMonth) < 0;
}

/// Money short enough to stand over a chart's bar: ₹48,000, ₹6.1L.
String hostSalesCompactMoney(String locale, String currencyCode, int minor) {
  final major = currencyMajorUnits(minor, currencyCode);
  if (major < 100000) {
    return NumberFormat.simpleCurrency(
      locale: moneyFormatLocale(locale, currencyCode),
      name: currencyCode,
      decimalDigits: 0,
    ).format(major);
  }
  final format = NumberFormat.compactSimpleCurrency(
    locale: moneyFormatLocale(locale, currencyCode),
    name: currencyCode,
  );
  final text = format.format(major);
  // Two figures say enough once there is a decimal point: 3.85L is 3.9L.
  return text.contains('.')
      ? (format..maximumSignificantDigits = 2).format(major)
      : text;
}

/// Money as Sales prints it: whole rupees where there are no paise, such as
/// ₹1,48,000 or ₹70.75. Rupees in English group the Indian way.
String hostSalesMoney(String locale, String currencyCode, int minor) {
  final factor = currencyDefinitionForCode(currencyCode).minorUnitFactor;
  final format = NumberFormat.simpleCurrency(
    locale: moneyFormatLocale(locale, currencyCode),
    name: currencyCode,
    decimalDigits: minor % factor == 0 ? 0 : null,
  );
  return format.format(currencyMajorUnits(minor, currencyCode));
}
