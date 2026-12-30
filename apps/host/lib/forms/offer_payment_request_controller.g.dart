// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offer_payment_request_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// One offer's payment request: its preview when the offer opens, then where
/// it went. A changed offer is a new version, so it is previewed again.

@ProviderFor(HostOfferPaymentRequestController)
final hostOfferPaymentRequestControllerProvider =
    HostOfferPaymentRequestControllerFamily._();

/// One offer's payment request: its preview when the offer opens, then where
/// it went. A changed offer is a new version, so it is previewed again.
final class HostOfferPaymentRequestControllerProvider
    extends
        $AsyncNotifierProvider<
          HostOfferPaymentRequestController,
          HostOfferPaymentRequest
        > {
  /// One offer's payment request: its preview when the offer opens, then where
  /// it went. A changed offer is a new version, so it is previewed again.
  HostOfferPaymentRequestControllerProvider._({
    required HostOfferPaymentRequestControllerFamily super.from,
    required HostOfferVersion super.argument,
  }) : super(
         retry: null,
         name: r'hostOfferPaymentRequestControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() =>
      _$hostOfferPaymentRequestControllerHash();

  @override
  String toString() {
    return r'hostOfferPaymentRequestControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostOfferPaymentRequestController create() =>
      HostOfferPaymentRequestController();

  @override
  bool operator ==(Object other) {
    return other is HostOfferPaymentRequestControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostOfferPaymentRequestControllerHash() =>
    r'd14180a9c5165b708c0ccf877f1ce98addb94af0';

/// One offer's payment request: its preview when the offer opens, then where
/// it went. A changed offer is a new version, so it is previewed again.

final class HostOfferPaymentRequestControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostOfferPaymentRequestController,
          AsyncValue<HostOfferPaymentRequest>,
          HostOfferPaymentRequest,
          FutureOr<HostOfferPaymentRequest>,
          HostOfferVersion
        > {
  HostOfferPaymentRequestControllerFamily._()
    : super(
        retry: null,
        name: r'hostOfferPaymentRequestControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One offer's payment request: its preview when the offer opens, then where
  /// it went. A changed offer is a new version, so it is previewed again.

  HostOfferPaymentRequestControllerProvider call(HostOfferVersion offer) =>
      HostOfferPaymentRequestControllerProvider._(argument: offer, from: this);

  @override
  String toString() => r'hostOfferPaymentRequestControllerProvider';
}

/// One offer's payment request: its preview when the offer opens, then where
/// it went. A changed offer is a new version, so it is previewed again.

abstract class _$HostOfferPaymentRequestController
    extends $AsyncNotifier<HostOfferPaymentRequest> {
  late final _$args = ref.$arg as HostOfferVersion;
  HostOfferVersion get offer => _$args;

  FutureOr<HostOfferPaymentRequest> build(HostOfferVersion offer);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<HostOfferPaymentRequest>,
              HostOfferPaymentRequest
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<HostOfferPaymentRequest>,
                HostOfferPaymentRequest
              >,
              AsyncValue<HostOfferPaymentRequest>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
