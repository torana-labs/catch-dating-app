import 'dart:convert';

import 'package:catch_events/domain/manager_event_setup_preferences.dart';

/// A payment link: the organizer's own payment page, on with its url or off.
/// The organizer's link may keep its url while off; an event's link is on
/// with a url or off with none
/// (contracts/shared/collection_methods.schema.json and
/// contracts/embedded/event_payment_terms.schema.json).
class PaymentLink {
  const PaymentLink({required this.enabled, this.url});

  /// Off, with no url.
  static const off = PaymentLink(enabled: false);

  /// On with [url].
  const PaymentLink.on(String this.url) : enabled = true;

  final bool enabled;
  final String? url;

  /// Exactly `{enabled, url}`: a bool and a url or null.
  factory PaymentLink.fromJson(Object? json) {
    if (json is! Map ||
        json.length != 2 ||
        json['enabled'] is! bool ||
        !json.containsKey('url') ||
        (json['url'] != null && json['url'] is! String)) {
      throw const FormatException('Invalid payment link');
    }
    final link = PaymentLink(
      enabled: json['enabled'] as bool,
      url: json['url'] as String?,
    );
    if (!link.isValid) throw const FormatException('Invalid payment link');
    return link;
  }

  /// On needs a url, and a url passes the one payment-link rule.
  bool get isValid =>
      (!enabled || url != null) &&
      (url == null || isCanonicalPublicPaymentPageUrl(url!));

  Map<String, Object?> toJson() => {'enabled': enabled, 'url': url};

  @override
  bool operator ==(Object other) =>
      other is PaymentLink && other.enabled == enabled && other.url == url;

  @override
  int get hashCode => Object.hash(enabled, url);

  @override
  String toString() => 'PaymentLink($enabled, $url)';
}

/// A local transfer rail from the payments catalog and the organizer's payee
/// on it. The server checks the rail and payee against the catalog and the
/// organizer's country.
class LocalTransferMethod {
  const LocalTransferMethod({required this.enabled, this.rail, this.payee});

  static const off = LocalTransferMethod(enabled: false);

  final bool enabled;
  final String? rail;
  final String? payee;

  static final _rail = RegExp(r'^[A-Za-z][A-Za-z0-9]{0,39}$');

  factory LocalTransferMethod.fromJson(Object? json) {
    if (json is! Map ||
        json.length != 3 ||
        json['enabled'] is! bool ||
        !json.containsKey('rail') ||
        !json.containsKey('payee')) {
      throw const FormatException('Invalid local transfer');
    }
    final rail = json['rail'];
    final payee = json['payee'];
    if ((rail != null && (rail is! String || !_rail.hasMatch(rail))) ||
        (payee != null &&
            (payee is! String || payee.isEmpty || payee.length > 256))) {
      throw const FormatException('Invalid local transfer');
    }
    return LocalTransferMethod(
      enabled: json['enabled'] as bool,
      rail: rail as String?,
      payee: payee as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'rail': rail,
    'payee': payee,
  };

  @override
  bool operator ==(Object other) =>
      other is LocalTransferMethod &&
      other.enabled == enabled &&
      other.rail == rail &&
      other.payee == payee;

  @override
  int get hashCode => Object.hash(enabled, rail, payee);
}

/// The host-attested ways an organizer collects money: its payment link, a
/// local transfer and cash. Every method starts off. Provider checkout is not
/// one of them; it follows the organizer's payment connections.
class OrganizerCollectionMethods {
  const OrganizerCollectionMethods({
    this.paymentLink = PaymentLink.off,
    this.localTransfer = LocalTransferMethod.off,
    this.cashEnabled = false,
  });

  /// Every method off with no details.
  static const allOff = OrganizerCollectionMethods();

  final PaymentLink paymentLink;
  final LocalTransferMethod localTransfer;
  final bool cashEnabled;

  /// Exactly `{paymentLink, localTransfer, cash}`; any other key, or a
  /// missing one, is a [FormatException].
  factory OrganizerCollectionMethods.fromJson(Object? json) {
    if (json is! Map ||
        json.length != 3 ||
        !json.containsKey('paymentLink') ||
        !json.containsKey('localTransfer')) {
      throw const FormatException('Invalid collection methods');
    }
    final cash = json['cash'];
    if (cash is! Map || cash.length != 1 || cash['enabled'] is! bool) {
      throw const FormatException('Invalid collection methods');
    }
    return OrganizerCollectionMethods(
      paymentLink: PaymentLink.fromJson(json['paymentLink']),
      localTransfer: LocalTransferMethod.fromJson(json['localTransfer']),
      cashEnabled: cash['enabled'] as bool,
    );
  }

  /// A copy with the payment link replaced; the other methods stay as read.
  OrganizerCollectionMethods withPaymentLink(PaymentLink link) =>
      OrganizerCollectionMethods(
        paymentLink: link,
        localTransfer: localTransfer,
        cashEnabled: cashEnabled,
      );

  /// A copy with the local transfer replaced; the other methods stay as read.
  OrganizerCollectionMethods withLocalTransfer(LocalTransferMethod transfer) =>
      OrganizerCollectionMethods(
        paymentLink: paymentLink,
        localTransfer: transfer,
        cashEnabled: cashEnabled,
      );

  Map<String, Object?> toJson() => {
    'paymentLink': paymentLink.toJson(),
    'localTransfer': localTransfer.toJson(),
    'cash': {'enabled': cashEnabled},
  };

  @override
  bool operator ==(Object other) =>
      other is OrganizerCollectionMethods &&
      other.paymentLink == paymentLink &&
      other.localTransfer == localTransfer &&
      other.cashEnabled == cashEnabled;

  @override
  int get hashCode => Object.hash(paymentLink, localTransfer, cashEnabled);
}

/// Whether [raw], a command a journal kept on the phone, came from a Host
/// build before the payment link: its `changes` (organizer defaults) or
/// `intents` (event preferences and offer settings) carry the deprecated
/// `reusablePaymentPage`.
///
/// Journals treat such a command as settled and drop it instead of
/// replaying it. The server either applied it or did not, and the live views
/// show which; replaying it would send the deprecated field, and rewriting it
/// under the same request id would not be the request the server may already
/// hold. Anything else, readable or not, is left to the journal as before.
bool isLegacyPaymentPageCommand(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return false;
  }
  if (decoded is! Map) return false;
  for (final key in const ['changes', 'intents']) {
    final body = decoded[key];
    if (body is Map && body.containsKey('reusablePaymentPage')) return true;
  }
  return false;
}
