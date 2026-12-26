import 'package:catch_payments/domain/host_sales.dart';
import 'package:meta/meta.dart';

/// What an organizer's members paid in one currency in one month. Amounts
/// are in minor units.
@immutable
class HostMembershipSales {
  const HostMembershipSales({
    required this.month,
    required this.currency,
    required this.paymentCount,
    required this.paidMinor,
    required this.receivedMinor,
  });

  final HostSalesMonth month;
  final String currency;
  final int paymentCount;

  /// What members paid.
  final int paidMinor;

  /// What of it went to the organizer's account, before the provider's fees.
  final int receivedMinor;

  @override
  bool operator ==(Object other) =>
      other is HostMembershipSales &&
      other.month == month &&
      other.currency == currency &&
      other.paymentCount == paymentCount &&
      other.paidMinor == paidMinor &&
      other.receivedMinor == receivedMinor;

  @override
  int get hashCode =>
      Object.hash(month, currency, paymentCount, paidMinor, receivedMinor);
}
