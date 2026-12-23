/// Wire types for `managePublicEventCheckout`, the organizer-routed paid
/// admission. Guests pay the organizer's own provider account (Razorpay,
/// Khalti, eSewa or Stripe); Catch only verifies, admits and refunds through
/// the organizer's connection.
library;

import 'package:catch_payments/data/payment_next_action.dart';

export 'package:catch_payments/data/payment_next_action.dart';
export 'package:catch_payments/domain/organizer_payment_method.dart';

/// Payment ledger ids of organizer-routed admissions. A Consumer booking with
/// such a `paymentId` is cancelled and refunded through the organizer.
bool isOrganizerPaymentId(String? paymentId) =>
    paymentId != null && paymentId.startsWith('pp_');

/// A ledger id exactly as the server writes it, and so as a payment return
/// link (`/app/booking/<eventId>?payment=<paymentId>`) carries it.
bool isOrganizerPaymentLinkId(String? value) =>
    value != null && _paymentLinkId.hasMatch(value);

final _paymentLinkId = RegExp(r'^pp_[a-f0-9]{32}$');

/// The `payment` a return link (`/app/booking/<eventId>?payment=<paymentId>`)
/// carries, or empty when it carries none. A missing or malformed id is
/// kept, so the app says the link is not valid.
String paymentIdFromReturnLink(Uri uri) => uri.queryParameters['payment'] ?? '';

final class OrganizerCheckout {
  const OrganizerCheckout({
    required this.publicToken,
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.description,
    required this.expiresAtMillis,
  });

  final String publicToken;
  final String orderId;
  final int amountPaise;
  final String currency;
  final String description;
  final int expiresAtMillis;
}

final class OrganizerCheckoutPayment {
  const OrganizerCheckoutPayment({
    required this.paymentId,
    required this.status,
    required this.amountPaise,
    required this.currency,
    this.provider,
    this.checkout,
    PaymentNextAction? nextAction,
    this.expiresAtMillis,
    this.refundQuotePaise,
    this.refundDeadlineMillis,
  }) : // Absent means the legacy rule; the public getter applies it.
       // ignore: prefer_initializing_formals
       _nextAction = nextAction;

  final String paymentId;
  final String status;
  final int amountPaise;
  final String currency;

  /// The payments catalog id of the provider that runs this payment, or null
  /// from a server that does not say.
  final String? provider;
  final OrganizerCheckout? checkout;

  final PaymentNextAction? _nextAction;

  /// What the app opens to pay, or null when there is nothing to open. A
  /// payment without one is read as an older server means it.
  PaymentNextAction? get nextAction =>
      _nextAction ?? PaymentNextAction.legacy(hasCheckout: checkout != null);

  /// When this payment's checkout or hosted page stops taking the payment.
  final int? expiresAtMillis;

  /// Server-quoted guest refund; null when the guest can no longer cancel.
  final int? refundQuotePaise;

  /// Frozen full-refund deadline for this payment's cancellation terms.
  final int? refundDeadlineMillis;

  /// The ledger can no longer admit; a new attempt needs a fresh quote.
  bool get isClosed =>
      const {'expired', 'refunded', 'cancelled', 'failed'}.contains(status);

  /// Provider capture is known and admission is converging on the server.
  bool get isConfirming => const {
    'verifying',
    'captured',
    'orderUnknown',
    'creatingOrder',
  }.contains(status);
}

final class OrganizerCheckoutResponse {
  const OrganizerCheckoutResponse({
    required this.quote,
    required this.payment,
    required this.admitted,
  });

  /// The exact server quote, echoed back unchanged as `reviewedQuote`.
  final Map<String, Object?>? quote;
  final OrganizerCheckoutPayment? payment;
  final bool admitted;

  factory OrganizerCheckoutResponse.fromCallableData(
    Object? data, {
    required String eventId,
    String? paymentId,
  }) {
    Never invalid() => throw const OrganizerCheckoutFormatException();
    if (data is! Map) invalid();
    if (data['serverTimeMillis'] is! num) invalid();
    final rawQuote = data['quote'];
    Map<String, Object?>? quote;
    if (rawQuote != null) {
      if (rawQuote is! Map ||
          rawQuote['eventId'] != eventId ||
          !_currencyCode(rawQuote['currency']) ||
          _int(rawQuote['amountPaise']) == null) {
        invalid();
      }
      quote = _jsonMap(rawQuote);
    }
    OrganizerCheckoutPayment? payment;
    final rawPayment = data['payment'];
    if (rawPayment != null) {
      if (rawPayment is! Map ||
          rawPayment['eventId'] != eventId ||
          (paymentId != null && rawPayment['paymentId'] != paymentId)) {
        invalid();
      }
      final id = rawPayment['paymentId'];
      final status = rawPayment['status'];
      final amount = _int(rawPayment['amountPaise']);
      final currency = rawPayment['currency'];
      if (id is! String ||
          !isOrganizerPaymentId(id) ||
          status is! String ||
          amount == null ||
          currency is! String ||
          !_currencyCode(currency)) {
        invalid();
      }
      final rawCheckout = rawPayment['checkout'];
      OrganizerCheckout? checkout;
      if (rawCheckout != null) {
        if (rawCheckout is! Map) invalid();
        final token = rawCheckout['publicToken'];
        final orderId = rawCheckout['orderId'];
        final checkoutAmount = _int(rawCheckout['amountPaise']);
        final description = rawCheckout['description'];
        final expires = _int(rawCheckout['expiresAtMillis']);
        if (token is! String ||
            token.isEmpty ||
            orderId is! String ||
            !orderId.startsWith('order_') ||
            checkoutAmount != amount ||
            rawCheckout['currency'] != currency ||
            description is! String ||
            expires == null) {
          invalid();
        }
        checkout = OrganizerCheckout(
          publicToken: token,
          orderId: orderId,
          amountPaise: checkoutAmount!,
          currency: currency,
          description: description,
          expiresAtMillis: expires,
        );
      }
      // Absent on older servers, which only offer Razorpay's checkout.
      final PaymentNextAction? nextAction;
      if (rawPayment.containsKey('nextAction')) {
        nextAction = PaymentNextAction.tryParse(
          rawPayment['nextAction'],
          hasCheckout: checkout != null,
        );
        if (nextAction == null ||
            !const {'checkoutReady', 'failed'}.contains(status)) {
          invalid();
        }
      } else {
        nextAction = PaymentNextAction.legacy(hasCheckout: checkout != null);
      }
      final provider = rawPayment['provider'];
      final cancellationQuote = rawPayment['cancellationQuote'];
      final cancellationPolicy = rawPayment['cancellationPolicy'];
      payment = OrganizerCheckoutPayment(
        paymentId: id,
        status: status,
        amountPaise: amount,
        currency: currency,
        provider: provider is String ? provider : null,
        checkout: checkout,
        nextAction: nextAction,
        expiresAtMillis: _int(rawPayment['expiresAtMillis']),
        refundQuotePaise: cancellationQuote is Map
            ? _int(cancellationQuote['refundAmountPaise'])
            : null,
        refundDeadlineMillis: cancellationPolicy is Map
            ? _int(cancellationPolicy['refundDeadlineMillis'])
            : null,
      );
    }
    final admission = data['admission'];
    if (admission != null &&
        (admission is! Map || admission['eventId'] != eventId)) {
      invalid();
    }
    if (quote != null && (payment != null || admission != null)) invalid();
    return OrganizerCheckoutResponse(
      quote: quote,
      payment: payment,
      admitted: admission != null,
    );
  }
}

/// A prepared (or already admitted) organizer-routed payment for one event.
final class OrganizerCheckoutSession {
  const OrganizerCheckoutSession({
    required this.eventId,
    required this.payment,
    required this.admitted,
  });

  final String eventId;
  final OrganizerCheckoutPayment payment;
  final bool admitted;
}

final class OrganizerCheckoutFormatException implements Exception {
  const OrganizerCheckoutFormatException();
}

/// An ISO 4217 code, as `paymentCurrency` in the contracts. The market
/// catalog, not the client, decides which currencies a payment may use.
bool _currencyCode(Object? value) =>
    value is String && RegExp(r'^[A-Z]{3}$').hasMatch(value);

int? _int(Object? value) =>
    value is num && value == value.truncate() ? value.toInt() : null;

Map<String, Object?> _jsonMap(Map<Object?, Object?> value) => {
  for (final entry in value.entries)
    entry.key as String: switch (entry.value) {
      final Map<Object?, Object?> nested => _jsonMap(nested),
      final other => other,
    },
};
