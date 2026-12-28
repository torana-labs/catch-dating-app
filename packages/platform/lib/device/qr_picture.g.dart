// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'qr_picture.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reads QR codes from saved pictures, or null in a browser, where the
/// scanner reads only the camera.

@ProviderFor(qrPictureReader)
final qrPictureReaderProvider = QrPictureReaderProvider._();

/// Reads QR codes from saved pictures, or null in a browser, where the
/// scanner reads only the camera.

final class QrPictureReaderProvider
    extends
        $FunctionalProvider<
          QrPictureReader?,
          QrPictureReader?,
          QrPictureReader?
        >
    with $Provider<QrPictureReader?> {
  /// Reads QR codes from saved pictures, or null in a browser, where the
  /// scanner reads only the camera.
  QrPictureReaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'qrPictureReaderProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$qrPictureReaderHash();

  @$internal
  @override
  $ProviderElement<QrPictureReader?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  QrPictureReader? create(Ref ref) {
    return qrPictureReader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QrPictureReader? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QrPictureReader?>(value),
    );
  }
}

String _$qrPictureReaderHash() => r'6c8d7941003b4a7ecfe2aef2f35111694f4f00d9';
