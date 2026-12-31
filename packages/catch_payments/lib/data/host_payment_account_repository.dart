import 'package:catch_payments/data/payment_callable_requests.dart';
import 'package:catch_payments/data/payment_callable_responses.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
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
    return withBackendErrorContext(
      () async {
        final result = await _functions
            .httpsCallable('createStripeHostOnboardingLink')
            .call<Object?>(
              CreateStripeHostOnboardingLinkCallableRequest(
                organizerId: organizerId,
                country: country,
                defaultCurrency: defaultCurrency,
              ).toJson(),
            );
        return StripeHostOnboardingLinkCallableResponse.fromCallableData(
          result.data,
        );
      },
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'create Stripe onboarding link',
        resource: _collectionPath,
      ),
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
  }) => withBackendErrorContext(
    () => _functions.httpsCallable('createRazorpayHostPaymentAccount').call({
      'organizerId': organizerId,
      ...details.toJson(),
    }),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create Razorpay host payment account',
      resource: _collectionPath,
    ),
  );

  /// Has the server read the organizer's onboarded account at [provider]
  /// again, and returns it as the server rewrote it.
  Future<HostPaymentAccountRefreshCallableResponse> refreshStatus({
    required String organizerId,
    required HostPaymentProvider provider,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(switch (provider) {
            HostPaymentProvider.razorpay => 'refreshRazorpayHostPaymentAccount',
            HostPaymentProvider.stripe => 'refreshStripeHostPaymentAccount',
          })
          .call<Object?>(<String, Object?>{'organizerId': organizerId});
      return HostPaymentAccountRefreshCallableResponse.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'refresh host payment account status',
      resource: _collectionPath,
    ),
  );
}
