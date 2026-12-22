import 'dart:convert';

/// What the guest's app does next to pay, whatever the provider. Mirrors
/// `contracts/shared/payment_next_action.schema.json` and the website's
/// `shared/payments/nextAction.ts`.
sealed class PaymentNextAction {
  const PaymentNextAction();

  /// The provider that runs this step: a catalog provider id.
  String get provider;

  /// The action a payment's `nextAction` names, or null when it is malformed,
  /// names a provider this app has no checkout for, sends the guest off the
  /// provider hosts, or disagrees with the payment's checkout block: an SDK
  /// checkout needs one, the hosted pages none. A null action takes the same
  /// path as any other step this app cannot follow.
  static PaymentNextAction? tryParse(
    Object? value, {
    required bool hasCheckout,
  }) {
    if (value is! Map) return null;
    switch (value['type']) {
      // The legacy spelling of sdkCheckout for Razorpay, which servers emit
      // until every installed app reads sdkCheckout.
      case 'razorpayCheckout':
        return _exactly(value, const {'type'}) && hasCheckout
            ? const SdkCheckoutAction(SdkCheckoutAction.razorpay)
            : null;
      case 'sdkCheckout':
        final provider = value['provider'];
        return _exactly(value, const {'type', 'provider'}) &&
                SdkCheckoutAction.providers.contains(provider) &&
                hasCheckout
            ? SdkCheckoutAction(provider as String)
            : null;
      case 'redirect':
        final url = providerPageUri(value['url']);
        return _exactly(value, const {'type', 'url'}) &&
                url != null &&
                !hasCheckout
            ? RedirectPaymentAction(url)
            : null;
      case 'formPost':
        final url = providerPageUri(value['url']);
        final fields = _fields(value['fields']);
        return _exactly(value, const {'type', 'url', 'fields'}) &&
                url != null &&
                fields != null &&
                !hasCheckout
            ? FormPostPaymentAction(url, fields)
            : null;
      default:
        return null;
    }
  }

  /// What an older server means when it sends no `nextAction`: Razorpay's
  /// checkout when the payment has a checkout block, else nothing to open.
  static PaymentNextAction? legacy({required bool hasCheckout}) =>
      hasCheckout ? const SdkCheckoutAction(SdkCheckoutAction.razorpay) : null;

  /// [value] as a provider page, or null for any other address. Only the
  /// providers' own https hosts are allowed, so a response can never send
  /// a guest anywhere else.
  static Uri? providerPageUri(Object? value) {
    if (value is! String ||
        value.length > 2048 ||
        !_providerPage.hasMatch(value)) {
      return null;
    }
    return Uri.tryParse(value);
  }

  static final _providerPage = RegExp(
    r'^https://(pay\.khalti\.com|test-pay\.khalti\.com|epay\.esewa\.com\.np|rc-epay\.esewa\.com\.np|checkout\.stripe\.com)/',
  );
  static final _fieldName = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,63}$');

  static bool _exactly(Map<Object?, Object?> value, Set<String> keys) =>
      value.length == keys.length && keys.every(value.containsKey);

  static Map<String, String>? _fields(Object? value) {
    if (value is! Map || value.length > 30) return null;
    final fields = <String, String>{};
    for (final MapEntry(:key, value: field) in value.entries) {
      if (key is! String ||
          !_fieldName.hasMatch(key) ||
          field is! String ||
          field.length > 2048) {
        return null;
      }
      fields[key] = field;
    }
    return Map.unmodifiable(fields);
  }
}

/// A provider's own checkout SDK, opened over the app with the payment's
/// checkout block. `ProviderCheckoutFactory` opens the [provider]'s SDK.
final class SdkCheckoutAction extends PaymentNextAction {
  const SdkCheckoutAction(this.provider);

  static const razorpay = 'razorpay';

  /// The catalog providers whose `guestAction` is `sdk` and that this app
  /// can open, as `sdkCheckoutProvider` in the contract.
  static const providers = {razorpay};

  @override
  final String provider;

  @override
  bool operator ==(Object other) =>
      other is SdkCheckoutAction && other.provider == provider;

  @override
  int get hashCode => Object.hash(SdkCheckoutAction, provider);
}

/// [SdkCheckoutAction] by its pre-#3186 name, kept for callers that still
/// test for it. Only Razorpay parses to an SDK checkout today, so the two are
/// the same; retire this alias, and have callers check
/// [SdkCheckoutAction.provider], before a second provider joins
/// [SdkCheckoutAction.providers].
typedef RazorpayCheckoutAction = SdkCheckoutAction;

/// A provider's hosted payment page (Khalti, eSewa, Stripe Checkout). The
/// guest pays there; coming back to the app is never evidence of payment, so
/// the app then asks the server for the payment's status.
sealed class HostedPaymentPageAction extends PaymentNextAction {
  const HostedPaymentPageAction(this.url);

  /// The provider's page, on one of its own hosts.
  final Uri url;

  /// The provider the page belongs to, for receipts and the pending screen.
  @override
  String get provider => switch (url.host) {
    'pay.khalti.com' || 'test-pay.khalti.com' => 'khalti',
    'epay.esewa.com.np' || 'rc-epay.esewa.com.np' => 'esewa',
    _ => 'stripe',
  };
}

/// Open the provider's page at [url].
final class RedirectPaymentAction extends HostedPaymentPageAction {
  const RedirectPaymentAction(super.url);
}

/// Post [fields] to the provider's page at [url], as eSewa expects.
final class FormPostPaymentAction extends HostedPaymentPageAction {
  const FormPostPaymentAction(super.url, this.fields);

  final Map<String, String> fields;

  /// The website's form-post page for this action. A browser opened by the
  /// app cannot be told to POST, so the website's `/pay/continue` page reads
  /// the action from the fragment, checks the provider host again, and posts
  /// the form. A fragment never reaches a server, so the fields stay out of
  /// request logs.
  Uri continueUri(Uri publicSiteUrl) => publicSiteUrl
      .resolve('/pay/continue')
      .replace(
        fragment: base64Url
            .encode(
              utf8.encode(
                jsonEncode({
                  'type': 'formPost',
                  'url': url.toString(),
                  'fields': fields,
                }),
              ),
            )
            .replaceAll('=', ''),
      );
}
