import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a currency offers the transfer methods of its countries', () {
    for (final rail in CatalogTransferRail.values) {
      expect(rail.label, isNotEmpty);
      expect(rail.referenceLabel, isNotEmpty);
    }
    expect(transferRailsForCurrency('NPR'), [CatalogTransferRail.nepalQr]);
    expect(onlyTransferRailForCurrency(' aud '), CatalogTransferRail.payId);
  });

  test('a currency with no named method offers none', () {
    expect(transferRailsForCurrency('USD'), isEmpty);
    expect(onlyTransferRailForCurrency('USD'), isNull);
    expect(onlyTransferRailForCurrency('XYZ'), isNull);
  });
}
