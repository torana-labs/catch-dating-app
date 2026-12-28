import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_payments/domain/transfer_rails.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a payment QR says what the backend would say', () {
    final vectors = contractSchemaAt('parity/transfer_qr_vectors.json');
    final cases = (vectors['cases']! as List).cast<Map<String, Object?>>();
    expect(cases, isNotEmpty);
    for (final item in cases) {
      expect(
        transferQrPayload(
          CatalogTransferRail.values.byName(item['rail']! as String),
          payee: item['payee']! as String,
          payeeName: item['payeeName']! as String,
          amountMinor: item['amountMinor']! as int,
          currency: item['currency']! as String,
          note: item['note']! as String,
        ),
        item['payload'],
        reason: '$item',
      );
    }
  });

  test('a payee fits its method, and a method without one takes none', () {
    expect(
      isTransferPayee(CatalogTransferRail.upi, 'riverside@okbank'),
      isTrue,
    );
    expect(isTransferPayee(CatalogTransferRail.upi, 'riverside'), isFalse);
    expect(isTransferPayee(CatalogTransferRail.nepalQr, 'anything'), isFalse);
  });

  test('an own QR says whose account it pays', () {
    expect(
      transferQrOwner(CatalogTransferRail.nepalQr.payeeExample!),
      'LANTERN LANE',
    );
    for (final odd in ['', '00', '0099', '00xx01', '000201', '0002015901 ']) {
      expect(transferQrOwner(odd), isNull, reason: odd);
    }
  });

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
