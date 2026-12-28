// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payment_qr_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Lets the host choose a picture and reads the QR code in it, or null where
/// pictures cannot be read (a browser).

@ProviderFor(paymentQrPicture)
final paymentQrPictureProvider = PaymentQrPictureProvider._();

/// Lets the host choose a picture and reads the QR code in it, or null where
/// pictures cannot be read (a browser).

final class PaymentQrPictureProvider
    extends
        $FunctionalProvider<
          Future<PaymentQrPicture> Function()?,
          Future<PaymentQrPicture> Function()?,
          Future<PaymentQrPicture> Function()?
        >
    with $Provider<Future<PaymentQrPicture> Function()?> {
  /// Lets the host choose a picture and reads the QR code in it, or null where
  /// pictures cannot be read (a browser).
  PaymentQrPictureProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'paymentQrPictureProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$paymentQrPictureHash();

  @$internal
  @override
  $ProviderElement<Future<PaymentQrPicture> Function()?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<PaymentQrPicture> Function()? create(Ref ref) {
    return paymentQrPicture(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<PaymentQrPicture> Function()? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<Future<PaymentQrPicture> Function()?>(value),
    );
  }
}

String _$paymentQrPictureHash() => r'eae4b25806777c1cf9cbe8f2096aef951d1c23d6';
