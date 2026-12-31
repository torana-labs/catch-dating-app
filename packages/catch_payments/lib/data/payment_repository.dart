import 'dart:async';
import 'dart:math';

import 'package:catch_account/account.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/data/organizer_event_checkout.dart';
import 'package:catch_payments/data/payment_callable_requests.dart';
import 'package:catch_payments/data/payment_callable_responses.dart';
import 'package:catch_payments/data/razorpay_checkout.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'payment_repository.g.dart';
part 'payment_repository_organizer.dart';

class PaymentRepository {
  PaymentRepository(
    this._functions, {
    RazorpayCheckoutFactory? razorpayFactory,
    ExternalUrlLauncher? externalUrlLauncher,
    Future<void> Function()? hostedPageReturn,
    Uri? publicSiteUrl,
    bool Function()? isSessionCurrent,
    bool? isWebOverride,
    TargetPlatform? targetPlatformOverride,
  }) : // Keep the public adapter-factory name stable for app-package injection.
       _checkouts = ProviderCheckoutFactory(razorpay: razorpayFactory),
       _isSessionCurrent = isSessionCurrent ?? (() => true),
       _externalUrlLauncher =
           externalUrlLauncher ??
           ((uri, {mode = LaunchMode.platformDefault}) =>
               launchUrl(uri, mode: mode)),
       _hostedPageReturn = hostedPageReturn ?? nextAppReturn,
       _publicSiteUrl = publicSiteUrl ?? AppConfig.publicSiteUrl,
       // Keep these named parameters stable for payment tests and platform overrides.
       // ignore: prefer_initializing_formals
       _isWebOverride = isWebOverride,
       // ignore: prefer_initializing_formals
       _targetPlatformOverride = targetPlatformOverride;

  final FirebaseFunctions _functions;

  /// Each SDK provider's checkout, opened by the provider a payment names.
  final ProviderCheckoutFactory _checkouts;
  final ExternalUrlLauncher _externalUrlLauncher;

  /// Completes when the guest comes back to the app from a provider's page.
  final Future<void> Function() _hostedPageReturn;

  /// The website, whose `/pay/continue` page posts eSewa-style forms.
  final Uri _publicSiteUrl;
  final bool? _isWebOverride;
  final TargetPlatform? _targetPlatformOverride;
  final bool Function() _isSessionCurrent;
  _PaymentAttempt? _activeAttempt;

  /// Payments whose running attempt a payment return link took over: the
  /// link's screen shows the outcome, so the attempt's caller must not.
  final _returnLinkPayments = <String>{};
  bool _disposed = false;

  bool get supportsPaidBookings {
    if (_isWebOverride ?? kIsWeb) return false;

    final platform = _targetPlatformOverride ?? defaultTargetPlatform;

    return switch (platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS => _checkouts.supports(SdkCheckoutAction.razorpay),
      _ => false,
    };
  }

  bool supportsPaidBookingsForCurrency(String currencyCode) {
    final normalized = currencyCode.trim().toUpperCase();
    // The market's own split provider sells these seats through the
    // organizer's checkout; the rest go through legacy Catch Stripe.
    if (!usesLegacyCatchStripe(normalized)) return supportsPaidBookings;
    return normalized.length == 3;
  }

  // ── Paid event booking ──────────────────────────────────────────────────────

  /// Starts a paid booking outside the organizer's checkout.
  ///
  /// Where the market's own split provider serves the currency (the payments
  /// catalog's answer; India today), seats are sold only through the
  /// organizer's own account (see
  /// [OrganizerPaymentCheckout.prepareOrganizerCheckout]). Catch never creates
  /// an order on its own merchant account there, so it is refused here before
  /// any backend call. Other currencies open Stripe Checkout.
  ///
  /// [shownAmountMinor] is the price the guest agreed to. A session above it
  /// throws [EventPriceRoseException] before the payment page opens.
  Future<PaymentConfirmationData> processPayment({
    required String eventId,
    required String currencyCode,
    String? inviteCode,
    String? inviteLinkId,
    String? crossPathsPairHoldId,
    int? shownAmountMinor,
  }) async {
    if (!usesLegacyCatchStripe(currencyCode)) {
      throw const PaidBookingUnavailableException(
        PaidBookingUnavailableReason.notOfferedInApp,
      );
    }
    return _processStripeCheckout(
      eventId: eventId,
      inviteCode: inviteCode,
      inviteLinkId: inviteLinkId,
      crossPathsPairHoldId: crossPathsPairHoldId,
      shownAmountMinor: shownAmountMinor,
    );
  }

  Future<PaymentConfirmationData> _processStripeCheckout({
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
    String? crossPathsPairHoldId,
    int? shownAmountMinor,
  }) async {
    _requireCurrentSession();
    final result = await _createStripeCheckoutSession(
      eventId: eventId,
      inviteCode: inviteCode,
      inviteLinkId: inviteLinkId,
      crossPathsPairHoldId: crossPathsPairHoldId,
    );
    _requireCurrentSession();
    final session = _parseStripeCheckoutResponse(result.data);
    _requireShownPrice(session.amountMinor, shownAmountMinor);
    final opened = await withBackendErrorContext(
      () => _externalUrlLauncher(
        session.checkoutUrl,
        mode: LaunchMode.externalApplication,
      ),
      context: const BackendErrorContext(
        service: BackendService.external,
        action: 'open Stripe checkout',
        resource: 'payments',
      ),
      mapper: _paymentErrorMapper(
        fallbackMessage: 'Unable to open Stripe checkout.',
      ),
    );
    _requireCurrentSession();
    if (!opened) {
      throw const PaymentFailedException('Unable to open Stripe checkout.');
    }
    return PaymentConfirmationData(
      paymentId: session.paymentId,
      orderId: session.sessionId,
      amountInPaise: session.amountMinor,
      currency: session.currency,
      eventId: eventId,
      provider: 'stripe',
      status: PaymentStatus.pending,
      checkoutUrl: session.checkoutUrl,
    );
  }

  /// Refuses a price above the one the guest was shown. A lower one is theirs.
  void _requireShownPrice(Object? amount, int? shown) {
    if (shown != null && amount is int && amount > shown) {
      throw EventPriceRoseException(amountInPaise: amount);
    }
  }

  // ── Free event booking ──────────────────────────────────────────────────────

  /// Signs the current user up for a free event via the [signUpForFreeEvent]
  /// Cloud Function, which validates the event is free and checks capacity.
  Future<void> bookFreeEvent({
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
    String? crossPathsPairHoldId,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('signUpForFreeEvent')
        .call(
          EventBookingCallableRequest(
            eventId: eventId,
            inviteCode: inviteCode,
            inviteLinkId: inviteLinkId,
            crossPathsPairHoldId: crossPathsPairHoldId,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'book an event',
      resource: 'events',
    ),
    mapper: _eventBookingErrorMapper(
      fallbackMessage: 'Unable to book this event right now.',
    ),
  );

  // ── Razorpay callbacks ────────────────────────────────────────────────────

  void _onError(_PaymentAttempt attempt, RazorpayFailureResponse response) {
    if (!_ownsAttempt(attempt) || attempt.verifying) return;
    _failAttempt(attempt, _mapCheckoutFailure(response));
  }

  void _requireCurrentSession() {
    if (_disposed || !_isSessionCurrent()) {
      throw const SignInRequiredException('complete this payment');
    }
  }

  bool _ownsAttempt(_PaymentAttempt attempt) {
    if (!identical(_activeAttempt, attempt)) return false;
    if (_disposed || !_isSessionCurrent()) {
      _failAttempt(
        attempt,
        const SignInRequiredException('complete this payment'),
      );
      return false;
    }
    return true;
  }

  void _failAttempt(
    _PaymentAttempt attempt,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (!identical(_activeAttempt, attempt)) return;
    _releaseAttempt(attempt);
    attempt.result.completeError(error, stackTrace);
  }

  void _releaseAttempt(_PaymentAttempt attempt) {
    _activeAttempt = null;
    attempt.deadline?.cancel();
    try {
      attempt.checkout?.clear();
    } catch (error, stackTrace) {
      // Listener cleanup must not replace an authoritative payment result.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'payments',
          context: ErrorDescription('while detaching checkout callbacks'),
        ),
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final attempt = _activeAttempt;
    if (attempt != null) {
      _failAttempt(
        attempt,
        const SignInRequiredException('complete this payment'),
      );
    }
  }

  Future<HttpsCallableResult<Object?>> _createStripeCheckoutSession({
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
    String? crossPathsPairHoldId,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('createStripeCheckoutSession')
        .call<Object?>(
          CreateStripeCheckoutSessionCallableRequest(
            eventId: eventId,
            inviteCode: inviteCode?.trim(),
            inviteLinkId: inviteLinkId?.trim(),
            crossPathsPairHoldId: crossPathsPairHoldId?.trim(),
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create Stripe checkout session',
      resource: 'payments',
    ),
    mapper: _paymentErrorMapper(
      fallbackMessage: 'Unable to start Stripe checkout.',
    ),
  );

  StripeCheckoutSessionCallableResponse _parseStripeCheckoutResponse(
    Object? data,
  ) {
    try {
      return StripeCheckoutSessionCallableResponse.fromCallableData(data);
    } on StripeCheckoutSessionCallableResponseFormatException {
      throw const PaymentVerificationFailedException();
    }
  }

  AppException _normalizePaymentError(
    Object error, {
    required String fallbackMessage,
    PaymentFailureReason reason = PaymentFailureReason.notCompleted,
    StackTrace? stackTrace,
  }) {
    return normalizeBackendError(
      error,
      stackTrace: stackTrace,
      context: const BackendErrorContext(
        service: BackendService.payments,
        action: 'process payment',
        resource: 'payments',
      ),
      mapper: _paymentErrorMapper(
        fallbackMessage: fallbackMessage,
        reason: reason,
      ),
    );
  }

  AppException _mapCheckoutFailure(RazorpayFailureResponse response) {
    if (response.isCancelled) {
      return const PaymentCancelledException(
        context: BackendErrorContext(
          service: BackendService.payments,
          action: 'checkout',
          resource: 'payments',
        ),
      );
    }

    final message = response.message;
    return PaymentFailedException(
      message == null || message.isEmpty ? 'Unknown payment error.' : message,
      context: const BackendErrorContext(
        service: BackendService.payments,
        action: 'checkout',
        resource: 'payments',
      ),
    );
  }
}

/// Completes the next time the app comes back to the foreground after it
/// left it, as it does while a provider's page is open in the browser. A
/// brief inactive spell (a system sheet) does not count as leaving.
Future<void> nextAppReturn() {
  final returned = Completer<void>();
  var left = false;
  late final AppLifecycleListener listener;
  listener = AppLifecycleListener(
    onStateChange: (state) {
      switch (state) {
        case AppLifecycleState.hidden || AppLifecycleState.paused:
          left = true;
        case AppLifecycleState.resumed when left:
          listener.dispose();
          returned.complete();
        default:
      }
    },
  );
  return returned.future;
}

// Mutable lifecycle belongs to one reserved operation; receipt fields are
// captured from its immutable event id and server order, never shared globals.
final class _PaymentAttempt {
  _PaymentAttempt(this.eventId, {this.paymentId, required this.provider});
  final String eventId;

  /// The ledger payment an organizer attempt pays, so a payment return link
  /// for it can wait on this attempt instead of asking the server twice.
  final String? paymentId;

  /// Who takes the payment, for the receipt a return link builds.
  final String provider;
  final result = Completer<PaymentConfirmationData>();
  RazorpayCheckout? checkout;
  Timer? deadline;
  bool verifying = false;
}

BackendErrorMapper _paymentErrorMapper({
  required String fallbackMessage,
  PaymentFailureReason reason = PaymentFailureReason.notCompleted,
}) {
  return (error, stackTrace, context) {
    if (error is FirebaseFunctionsException) {
      final details = error.details;
      // The server names this refusal; it never falls back to Catch's account.
      if (error.code == 'failed-precondition' &&
          details is Map &&
          details['reason'] == 'organizerPaymentsNotReady') {
        return PaidBookingUnavailableException(
          PaidBookingUnavailableReason.organizerPaymentsNotReady,
          debugMessage: '${error.plugin}/${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          context: context,
        );
      }
      return PaymentFailedException(
        error.message == null || error.message!.isEmpty
            ? fallbackMessage
            : error.message!,
        reason: reason,
        debugMessage: '${error.plugin}/${error.code}: ${error.message}',
        cause: error,
        stackTrace: stackTrace,
        context: context,
      );
    }
    return PaymentFailedException(
      // Unexpected SDK/runtime errors may contain implementation details or
      // user data. Keep those diagnostics off the user-facing message.
      fallbackMessage,
      reason: reason,
      debugMessage: '${error.runtimeType}: $error',
      cause: error,
      stackTrace: stackTrace,
      context: context,
    );
  };
}

BackendErrorMapper _eventBookingErrorMapper({required String fallbackMessage}) {
  return (error, stackTrace, context) {
    if (error is FirebaseFunctionsException) {
      if (error.code == 'unauthenticated') {
        return SignInRequiredException(
          'book an event',
          debugMessage: '${error.plugin}/${error.code}: ${error.message}',
          cause: error,
          stackTrace: stackTrace,
          context: context,
        );
      }

      final message = error.message;
      return EventBookingFailedException(
        message == null || message.isEmpty ? fallbackMessage : message,
        debugMessage: '${error.plugin}/${error.code}: ${error.message}',
        cause: error,
        stackTrace: stackTrace,
        context: context,
      );
    }
    return null;
  };
}

// keepalive: account-free: payment repository is a shared Functions/link facade
// for checkout and confirmation flows.
@Riverpod(keepAlive: true)
PaymentRepository paymentRepository(Ref ref) {
  // Watched, so a new signed-in period gets its own repository.
  ref.watch(authenticatedSessionProvider);
  final session = ref.readSession();
  final repo = PaymentRepository(
    ref.watch(firebaseFunctionsProvider),
    razorpayFactory: ref.watch(razorpayCheckoutFactoryProvider),
    externalUrlLauncher: ref.watch(externalUrlLauncherProvider),
    isSessionCurrent: () =>
        ref.mounted && session != null && identical(ref.readSession(), session),
  );
  ref.onDispose(repo.dispose);
  return repo;
}
