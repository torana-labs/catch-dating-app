final class StripeCheckoutSessionCallableResponse {
  const StripeCheckoutSessionCallableResponse({
    required this.sessionId,
    required this.paymentId,
    required this.amountMinor,
    required this.currency,
    required this.checkoutUrl,
  });

  factory StripeCheckoutSessionCallableResponse.fromCallableData(Object? data) {
    if (data case final Map<Object?, Object?> map) {
      final sessionId = map['sessionId'] as String?;
      final paymentId = map['paymentId'] as String?;
      final amountMinor = (map['amountMinor'] as num?)?.toInt();
      final currency = map['currency'] as String?;
      final checkoutUrl = map['checkoutUrl'] as String?;
      final provider = map['provider'] as String?;

      if (sessionId != null &&
          sessionId.isNotEmpty &&
          paymentId != null &&
          paymentId.isNotEmpty &&
          amountMinor != null &&
          amountMinor > 0 &&
          currency != null &&
          currency.isNotEmpty &&
          checkoutUrl != null &&
          checkoutUrl.isNotEmpty &&
          provider == 'stripe') {
        return StripeCheckoutSessionCallableResponse(
          sessionId: sessionId,
          paymentId: paymentId,
          amountMinor: amountMinor,
          currency: currency,
          checkoutUrl: Uri.parse(checkoutUrl),
        );
      }
    }

    throw const StripeCheckoutSessionCallableResponseFormatException();
  }

  final String sessionId;
  final String paymentId;
  final int amountMinor;
  final String currency;
  final Uri checkoutUrl;
}

final class StripeCheckoutSessionCallableResponseFormatException
    implements Exception {
  const StripeCheckoutSessionCallableResponseFormatException();
}

final class StripeHostOnboardingLinkCallableResponse {
  const StripeHostOnboardingLinkCallableResponse({
    required this.accountId,
    required this.onboardingUrl,
  });

  factory StripeHostOnboardingLinkCallableResponse.fromCallableData(
    Object? data,
  ) {
    if (data case final Map<Object?, Object?> map) {
      final accountId = map['accountId'] as String?;
      final onboardingUrl = map['onboardingUrl'] as String?;
      if (accountId != null &&
          accountId.isNotEmpty &&
          onboardingUrl != null &&
          onboardingUrl.isNotEmpty) {
        return StripeHostOnboardingLinkCallableResponse(
          accountId: accountId,
          onboardingUrl: Uri.parse(onboardingUrl),
        );
      }
    }

    throw const StripeHostOnboardingLinkCallableResponseFormatException();
  }

  final String accountId;
  final Uri onboardingUrl;
}

final class StripeHostOnboardingLinkCallableResponseFormatException
    implements Exception {
  const StripeHostOnboardingLinkCallableResponseFormatException();
}

/// Where an organizer's onboarded payment account stands, as the
/// `organizerPaymentConnections` document's `status`.
enum HostPaymentAccountConnectionStatus {
  connecting,
  ready,
  needsAttention,
  disconnected,
}

/// What a host payment account refresh callable returns
/// (`refreshStripeHostPaymentAccount`, `refreshRazorpayHostPaymentAccount`):
/// `{connection}`, the organizer's onboarded account as the server just
/// rewrote it from the provider, or null when onboarding never started.
final class HostPaymentAccountRefreshCallableResponse {
  const HostPaymentAccountRefreshCallableResponse({required this.connection});

  /// Throws [HostPaymentAccountRefreshCallableResponseFormatException] for
  /// anything but a map with a `connection` key, so an unreadable answer is
  /// never taken for an organizer with no account.
  factory HostPaymentAccountRefreshCallableResponse.fromCallableData(
    Object? data,
  ) {
    if (data case final Map<Object?, Object?> map
        when map.containsKey('connection')) {
      return switch (map['connection']) {
        null => const HostPaymentAccountRefreshCallableResponse(
          connection: null,
        ),
        final Map<Object?, Object?> connection =>
          HostPaymentAccountRefreshCallableResponse(
            connection: HostPaymentAccountConnection._fromMap(connection),
          ),
        _ =>
          throw const HostPaymentAccountRefreshCallableResponseFormatException(),
      };
    }
    throw const HostPaymentAccountRefreshCallableResponseFormatException();
  }

  final HostPaymentAccountConnection? connection;
}

/// An organizer's onboarded account at a provider: only what the app shows,
/// never the document's tokens or timestamps.
final class HostPaymentAccountConnection {
  const HostPaymentAccountConnection({
    required this.status,
    required this.accountId,
    this.lastErrorCode,
    this.disconnected = false,
    this.onboardingComplete = false,
    this.chargesEnabled = false,
    this.payoutsEnabled = false,
    this.restricted = false,
    this.requirementsDue = false,
  });

  factory HostPaymentAccountConnection._fromMap(Map<Object?, Object?> map) {
    final status = HostPaymentAccountConnectionStatus.values
        .asNameMap()[map['status']];
    if (status == null) {
      throw const HostPaymentAccountRefreshCallableResponseFormatException();
    }
    final onboarding = switch (map['onboarding']) {
      final Map<Object?, Object?> onboarding => onboarding,
      _ => const <Object?, Object?>{},
    };
    bool listed(Object? value) => value is List && value.isNotEmpty;
    final accountId = map['accountId'];
    final lastErrorCode = map['lastErrorCode'];
    return HostPaymentAccountConnection(
      status: status,
      accountId: accountId is String && accountId.isNotEmpty ? accountId : null,
      lastErrorCode: lastErrorCode is String && lastErrorCode.isNotEmpty
          ? lastErrorCode
          : null,
      disconnected: map['disconnectedAt'] != null,
      onboardingComplete: onboarding['status'] == 'complete',
      chargesEnabled: onboarding['chargesEnabled'] == true,
      payoutsEnabled: onboarding['payoutsEnabled'] == true,
      restricted:
          onboarding['status'] == 'restricted' ||
          onboarding['disabledReason'] != null,
      requirementsDue:
          listed(onboarding['requirementsCurrentlyDue']) ||
          listed(onboarding['requirementsPastDue']),
    );
  }

  final HostPaymentAccountConnectionStatus status;

  /// The provider's account id; null before the provider made one.
  final String? accountId;

  /// Set when setup failed; the account takes no payments while it is.
  final String? lastErrorCode;

  /// The document records a disconnection.
  final bool disconnected;

  /// The provider reports onboarding complete.
  final bool onboardingComplete;
  final bool chargesEnabled;
  final bool payoutsEnabled;

  /// The provider restricted or disabled the account.
  final bool restricted;

  /// The provider still wants details, now or past due.
  final bool requirementsDue;

  /// Matches the server's checkout readiness check for an onboarded Stripe
  /// account (`readyAccount` in functions/src/domain/payments/stripe/
  /// stripeCollection.ts): the server takes payments on exactly this.
  bool get ready =>
      status == HostPaymentAccountConnectionStatus.ready &&
      !disconnected &&
      lastErrorCode == null &&
      accountId != null &&
      onboardingComplete &&
      chargesEnabled &&
      payoutsEnabled &&
      !restricted &&
      !requirementsDue;
}

final class HostPaymentAccountRefreshCallableResponseFormatException
    implements Exception {
  const HostPaymentAccountRefreshCallableResponseFormatException();
}
