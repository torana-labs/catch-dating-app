// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_offer_payment_request_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostOfferPaymentRequestRepository)
final hostOfferPaymentRequestRepositoryProvider =
    HostOfferPaymentRequestRepositoryProvider._();

final class HostOfferPaymentRequestRepositoryProvider
    extends
        $FunctionalProvider<
          HostOfferPaymentRequestRepository,
          HostOfferPaymentRequestRepository,
          HostOfferPaymentRequestRepository
        >
    with $Provider<HostOfferPaymentRequestRepository> {
  HostOfferPaymentRequestRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostOfferPaymentRequestRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$hostOfferPaymentRequestRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostOfferPaymentRequestRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostOfferPaymentRequestRepository create(Ref ref) {
    return hostOfferPaymentRequestRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostOfferPaymentRequestRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostOfferPaymentRequestRepository>(
        value,
      ),
    );
  }
}

String _$hostOfferPaymentRequestRepositoryHash() =>
    r'e949e9f498f66bbca880071460a2026bcf0be16c';
