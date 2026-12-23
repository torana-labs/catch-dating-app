// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'door_payment_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(doorPaymentController)
final doorPaymentControllerProvider = DoorPaymentControllerProvider._();

final class DoorPaymentControllerProvider
    extends
        $FunctionalProvider<
          DoorPaymentController,
          DoorPaymentController,
          DoorPaymentController
        >
    with $Provider<DoorPaymentController> {
  DoorPaymentControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'doorPaymentControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$doorPaymentControllerHash();

  @$internal
  @override
  $ProviderElement<DoorPaymentController> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DoorPaymentController create(Ref ref) {
    return doorPaymentController(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DoorPaymentController value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DoorPaymentController>(value),
    );
  }
}

String _$doorPaymentControllerHash() =>
    r'9bf802a8faff3fb08520fab5e050f539fc9c0ce9';
