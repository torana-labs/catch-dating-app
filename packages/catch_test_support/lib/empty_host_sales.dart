import 'package:catch_payments/domain/host_sales.dart';

/// The totals of a [month] without a sale.
HostSalesSummary emptyHostSales(HostSalesMonth month) => HostSalesSummary(
  month: month,
  paymentCount: 0,
  placeCount: 0,
  amountMinor: 0,
  refundedMinor: 0,
  providerFeeMinor: 0,
);
