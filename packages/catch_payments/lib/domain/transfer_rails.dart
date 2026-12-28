import 'package:catch_kernel/country_markets.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';

/// The transfer methods guests use where [currency] is the money, in catalog
/// order. Empty for a currency no market uses, or a country with no named
/// method.
List<CatalogTransferRail> transferRailsForCurrency(String currency) {
  final countries = countriesForCurrency(currency);
  return [
    for (final rail in CatalogTransferRail.values)
      if (rail.countries.any(countries.contains)) rail,
  ];
}

/// The one transfer method guests use where [currency] is the money, or null
/// when there is none or a choice of several. The server picks the same way
/// when a payment names no method.
CatalogTransferRail? onlyTransferRailForCurrency(String currency) {
  final rails = transferRailsForCurrency(currency);
  return rails.length == 1 ? rails.single : null;
}

/// Whether [payee] (a UPI ID, a PayID) fits [rail]. False for a rail that
/// takes no payee.
bool isTransferPayee(CatalogTransferRail rail, String payee) {
  final pattern = rail.payeePattern;
  return pattern != null && RegExp(pattern).hasMatch(payee);
}

final _placeholder = RegExp(r'\{([A-Za-z]+)\}');

/// The text of a payment QR on [rail]: built from the payee, or the
/// organizer's own QR as it is, which names no amount. Null when the method
/// has none, the payee does not fit or there is nothing to pay. The backend builds
/// the same text (`functions/src/platform/payments/paymentsCatalog.ts`).
String? transferQrPayload(
  CatalogTransferRail rail, {
  required String payee,
  required String payeeName,
  required int amountMinor,
  required String currency,
  required String note,
}) {
  if (rail.payeeIsQr) return isTransferPayee(rail, payee) ? payee : null;
  final template = rail.qrUriTemplate;
  if (template == null || amountMinor <= 0 || !isTransferPayee(rail, payee)) {
    return null;
  }
  final values = {
    'payee': payee,
    'payeeName': payeeName.trim(),
    'amount': _majorAmount(amountMinor, currency),
    'currency': currency,
    'note': note.trim(),
  };
  return template.replaceAllMapped(
    _placeholder,
    (match) => Uri.encodeComponent(values[match[1]] ?? ''),
  );
}

/// The amount in whole units, with every decimal the currency has.
String _majorAmount(int amountMinor, String currency) {
  final factor = currencyDefinitionForCode(currency).minorUnitFactor;
  final whole = amountMinor ~/ factor;
  if (factor == 1) return '$whole';
  final digits = '$factor'.length - 1;
  return '$whole.${'${amountMinor % factor}'.padLeft(digits, '0')}';
}

/// Whose account the organizer's own payment QR pays, as the bank wrote it in
/// the code (its merchant name, field 59), or null when it names nobody. For
/// the organizer to check before guests pay it.
String? transferQrOwner(String payee) {
  var at = 0;
  while (at + 4 <= payee.length) {
    final length = int.tryParse(payee.substring(at + 2, at + 4));
    if (length == null || at + 4 + length > payee.length) return null;
    if (payee.substring(at, at + 2) == '59') {
      final name = payee.substring(at + 4, at + 4 + length).trim();
      return name.isEmpty ? null : name;
    }
    at += 4 + length;
  }
  return null;
}
