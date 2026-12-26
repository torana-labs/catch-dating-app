import 'package:catch_kernel/country_markets.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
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
}

/// Sales as plain values: one month's totals, the months before it, and the
/// month's payments, for the organizer's owner only.
@immutable
class HostSalesState {
  const HostSalesState({
    required this.isOwner,
    required this.currencyCode,
    required this.month,
    required this.currentMonth,
    required this.filter,
    this.summary,
    this.history = const [],
    this.memberships,
    this.page,
    this.error,
  });

  /// Only the owner sees money; everyone else sees why not.
  final bool isOwner;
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

  /// What members paid in the month, one total per currency, apart from the
  /// sales above; null while first read.
  final List<HostMembershipSales>? memberships;

  /// The month's payments, newest first; null while first read.
  final HostSalesPage? page;

  /// The last read failed.
  final Object? error;

  bool get isCurrentMonth => month == currentMonth;
  bool get canGoNext => month.compareTo(currentMonth) < 0;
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
