import 'package:catch_forms/domain/forms/form_definition_fields.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:meta/meta.dart';

@immutable
class HostFormPayment {
  const HostFormPayment({
    required this.connectionId,
    required this.amountPaise,
    required this.description,
    required this.refundPolicy,
    this.currency = defaultCurrencyCode,
  });

  factory HostFormPayment.fromMap(Map<Object?, Object?> map) {
    final amount = map['amountPaise'];
    if (amount is! int || amount < 100 || amount > 10000000) {
      throw const FormatException('Invalid form payment amount.');
    }
    final currency = map['currency'];
    if (!isPaymentCurrencyCode(currency)) {
      throw const FormatException('Unsupported form payment currency.');
    }
    return HostFormPayment(
      connectionId: formDefinitionNullableString(map['connectionId']),
      amountPaise: amount,
      currency: currency! as String,
      description: formDefinitionStringValue(map['description']),
      refundPolicy: formDefinitionStringValue(map['refundPolicy']),
    );
  }
  final String? connectionId;

  /// In [currency]'s minor units, whatever the name says.
  final int amountPaise;

  /// The ISO 4217 code the fee is charged in.
  final String currency;
  final String description;
  final String refundPolicy;

  /// The fee as guests see it, in its own currency: ₹499 or Rs 499.50.
  String get amountText =>
      formatMinorCurrency(amountPaise, currencyCode: currency);

  /// The fee as the editor's amount field holds it: 499.00.
  String get rupees =>
      '${amountPaise ~/ 100}.${(amountPaise % 100).toString().padLeft(2, '0')}';

  /// Decimal input is converted exactly; no floating point money arithmetic.
  static int? parseRupees(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d{1,6}(?:\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    final paise =
        int.parse(parts.first) * 100 +
        (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
    return paise >= 100 && paise <= 10000000 ? paise : null;
  }

  Map<String, Object?> toJson() => {
    'connectionId': connectionId,
    'amountPaise': amountPaise,
    'currency': currency,
    'description': description,
    'refundPolicy': refundPolicy,
  };
}

/// An ISO 4217 code, as `paymentCurrency` in the contracts. Which currency a
/// payment may use is the market's call, never the client's.
bool isPaymentCurrencyCode(Object? value) =>
    value is String && RegExp(r'^[A-Z]{3}$').hasMatch(value);

enum HostFormPaymentConnectionStatus {
  connecting,
  ready,
  needsAttention,
  disconnected,
}

enum HostFormPaymentMode { test, live }

enum HostFormPaymentConnectionAction { list, begin, disconnect, refresh }

@immutable
class HostFormPaymentConnection {
  const HostFormPaymentConnection({
    required this.connectionId,
    required this.status,
    required this.mode,
    required this.accountId,
    required this.webhookVerified,
    this.lastErrorCode,
    this.chargedMemberCount = 0,
  });
  factory HostFormPaymentConnection.fromMap(Map<Object?, Object?> map) =>
      HostFormPaymentConnection(
        connectionId: formDefinitionStringValue(map['connectionId']),
        status: formDefinitionEnumByName(
          HostFormPaymentConnectionStatus.values,
          formDefinitionStringValue(map['status']),
          'payment connection status',
        ),
        mode: formDefinitionEnumByName(
          HostFormPaymentMode.values,
          formDefinitionStringValue(map['mode']),
          'payment mode',
        ),
        accountId: formDefinitionNullableString(map['accountId']),
        webhookVerified: map['webhookVerified'] == true,
        lastErrorCode: formDefinitionNullableString(map['lastErrorCode']),
        chargedMemberCount: switch (map['chargedMemberCount']) {
          final int count => count,
          _ => 0,
        },
      );
  final String connectionId;
  final HostFormPaymentConnectionStatus status;
  final HostFormPaymentMode mode;
  final String? accountId;
  final bool webhookVerified;

  /// Members who keep being charged on this account until the host ends their
  /// memberships. Zero from a server that cannot end them yet.
  final int chargedMemberCount;

  /// Set when the provider refused a token refresh or setup failed. The status
  /// can still read `ready`, but the server will not take payments on it.
  final String? lastErrorCode;

  /// Matches the server's checkout readiness check.
  bool get ready =>
      status == HostFormPaymentConnectionStatus.ready &&
      webhookVerified &&
      accountId != null &&
      lastErrorCode == null;

  bool get live => status != HostFormPaymentConnectionStatus.disconnected;
}

/// Where one provider's connection stands as payout setup presents it,
/// whichever provider it is. Getting paid keeps one per provider
/// the organizer's market offers, each read from that provider's
/// `organizerPaymentConnections` documents. Events, forms and memberships
/// all collect through the one ready account.
enum HostPaymentConnectionState {
  /// No live connection: offer Connect.
  notConnected,

  /// A connection is waiting for the provider's sign-in or checks to finish.
  connecting,

  /// Exactly the account the server takes payments on.
  ready,

  /// A live connection can no longer take payments: offer Reconnect.
  needsReconnect;

  /// The state of one provider from its connection documents, each given
  /// as its `status` and whether it matches the server's checkout readiness
  /// check. A disconnected document counts as none, and no document at all
  /// is [notConnected].
  static HostPaymentConnectionState fromConnections(
    Iterable<({HostFormPaymentConnectionStatus status, bool ready})>
    connections,
  ) {
    final live = [
      for (final connection in connections)
        if (connection.status != HostFormPaymentConnectionStatus.disconnected)
          connection,
    ];
    if (live.any((connection) => connection.ready)) return ready;
    if (live.isEmpty) return notConnected;
    return live.every(
          (connection) =>
              connection.status == HostFormPaymentConnectionStatus.connecting,
        )
        ? connecting
        : needsReconnect;
  }
}

@immutable
class HostFormPaymentSetup {
  const HostFormPaymentSetup({
    required this.available,
    required this.connections,
    this.authorizationUri,
    this.collection,
    this.membershipsNotEnded = 0,
  });
  factory HostFormPaymentSetup.fromCallableData(Object? data) {
    if (data is! Map<Object?, Object?> ||
        data['available'] is! bool ||
        data['connections'] is! List) {
      throw const FormatException('Invalid form payment setup.');
    }
    final rawUrl = formDefinitionNullableString(data['authorizationUrl']);
    final uri = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (rawUrl != null &&
        (uri == null ||
            uri.scheme != 'https' ||
            uri.host != 'auth.razorpay.com' ||
            uri.path != '/authorize' ||
            uri.userInfo.isNotEmpty ||
            uri.hasFragment ||
            uri.port != 443)) {
      throw const FormatException('Invalid payment authorization destination.');
    }
    return HostFormPaymentSetup(
      available: data['available']! as bool,
      collection: data['collection'] == null
          ? null
          : HostFormPaymentCollection.fromMap(
              data['collection'] as Map<Object?, Object?>,
            ),
      authorizationUri: uri,
      membershipsNotEnded: switch (data['membershipsNotEnded']) {
        final int count => count,
        _ => 0,
      },
      connections: List.unmodifiable(
        (data['connections']! as List).map(
          (value) =>
              HostFormPaymentConnection.fromMap(value as Map<Object?, Object?>),
        ),
      ),
    );
  }
  final bool available;
  final List<HostFormPaymentConnection> connections;
  final Uri? authorizationUri;
  final HostFormPaymentCollection? collection;

  /// How many memberships the last disconnect could not end. The account is
  /// still connected then.
  final int membershipsNotEnded;

  /// Connections that are not disconnected, newest first.
  List<HostFormPaymentConnection> get liveConnections =>
      connections.where((connection) => connection.live).toList();

  /// Where this provider's connection stands.
  HostPaymentConnectionState get connectionState =>
      HostPaymentConnectionState.fromConnections([
        for (final connection in connections)
          (status: connection.status, ready: connection.ready),
      ]);

  /// The organizer revoked Catch's access from the provider's side (#1255)
  /// and nothing ready has replaced it.
  bool get authorizationRevoked =>
      connectionState == HostPaymentConnectionState.needsReconnect &&
      liveConnections.any(
        (connection) => connection.lastErrorCode == 'authorizationRevoked',
      );

  /// Live connections that cannot take payments. Reconnecting disconnects
  /// these first, so the organizer keeps a single account.
  List<String> get staleConnectionIds => [
    for (final connection in liveConnections)
      if (!connection.ready) connection.connectionId,
  ];
}

enum HostFormCollectionRoute {
  disabled,
  razorpayRoute,
  razorpayOAuth,

  /// The organizer's own Khalti or eSewa account, in Nepali rupees.
  nepalDirect,
  stripeConnectDirect,
  stripeConnectDestination,
}

@immutable
class HostFormPaymentCollection {
  const HostFormPaymentCollection({
    required this.route,
    required this.mode,
    required this.ready,
    this.currency,
  });
  factory HostFormPaymentCollection.fromMap(Map<Object?, Object?> map) {
    if (map['ready'] is! bool) {
      throw const FormatException('Invalid collection readiness.');
    }
    return HostFormPaymentCollection(
      route: formDefinitionEnumByName(
        HostFormCollectionRoute.values,
        formDefinitionStringValue(map['route']),
        'collection route',
      ),
      mode: map['mode'] == null
          ? null
          : formDefinitionEnumByName(
              HostFormPaymentMode.values,
              formDefinitionStringValue(map['mode']),
              'collection mode',
            ),
      ready: map['ready']! as bool,
      currency: switch (map['currency']) {
        null => null,
        final Object code when isPaymentCurrencyCode(code) => code as String,
        _ => throw const FormatException('Invalid collection currency.'),
      },
    );
  }
  final HostFormCollectionRoute route;
  final HostFormPaymentMode? mode;
  final bool ready;

  /// The currency the route charges, which a new fee must use. Null from a
  /// server that predates it, or when no route is selected.
  final String? currency;
  bool get throughCatch => route == HostFormCollectionRoute.razorpayRoute;
  bool get throughOrganizer => route == HostFormCollectionRoute.razorpayOAuth;

  /// Paid into the organizer's own merchant account at a provider they
  /// connected with a key (Khalti in Nepal). Getting paid owns that
  /// connection, so a fee names no account of its own.
  bool get throughOwnMerchant => route == HostFormCollectionRoute.nepalDirect;
}
