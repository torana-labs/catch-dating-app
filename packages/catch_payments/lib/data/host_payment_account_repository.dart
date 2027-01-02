import 'package:catch_payments/data/payment_callable_requests.dart';
import 'package:catch_payments/data/payment_callable_responses.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_payment_account_repository.g.dart';

@riverpod
HostPaymentAccountRepository hostPaymentAccountRepository(Ref ref) {
  return HostPaymentAccountRepository(
    functions: ref.watch(firebaseFunctionsProvider),
  );
}

class HostPaymentAccountRepository {
  const HostPaymentAccountRepository({required this._functions});

  /// Payout accounts are organizer payment connections, which only the
  /// server reads; the app starts and refreshes onboarding through callables.
  static const _collectionPath = 'organizerPaymentConnections';

  final FirebaseFunctions _functions;

  Future<StripeHostOnboardingLinkCallableResponse> createOnboardingLink({
    required String organizerId,
    required HostPaymentProvider provider,
    required String country,
    required String defaultCurrency,
  }) {
    if (provider != HostPaymentProvider.stripe) {
      throw ArgumentError.value(provider, 'provider');
    }
    return _functions.callServer(
      'createStripeHostOnboardingLink',
      payload: CreateStripeHostOnboardingLinkCallableRequest(
        organizerId: organizerId,
        country: country,
        defaultCurrency: defaultCurrency,
      ).toJson(),
      action: 'create Stripe onboarding link',
      resource: _collectionPath,
      parse: StripeHostOnboardingLinkCallableResponse.fromCallableData,
    );
  }

  /// Opens a payout account from the organizer's business and bank details.
  /// Parked: organizers connect their own account instead. A screen for it
  /// belongs under the account card in Payments, shown only while the payment
  /// routing policy collects through Catch (`collection.throughCatch`).
  ///
  /// @feature payout-onboarding
  Future<void> createRazorpayAccount({
    required String organizerId,
    required RazorpayHostOnboardingDetails details,
  }) => _functions.tellServer(
    'createRazorpayHostPaymentAccount',
    payload: {'organizerId': organizerId, ...details.toJson()},
    action: 'create Razorpay host payment account',
    resource: _collectionPath,
  );

  /// Has the server read the organizer's onboarded account at [provider]
  /// again, and returns it as the server rewrote it.
  Future<HostPaymentAccountRefreshCallableResponse> refreshStatus({
    required String organizerId,
    required HostPaymentProvider provider,
  }) => _functions.callServer(
    switch (provider) {
      HostPaymentProvider.razorpay => 'refreshRazorpayHostPaymentAccount',
      HostPaymentProvider.stripe => 'refreshStripeHostPaymentAccount',
    },
    payload: {'organizerId': organizerId},
    action: 'refresh host payment account status',
    resource: _collectionPath,
    parse: HostPaymentAccountRefreshCallableResponse.fromCallableData,
  );
}
