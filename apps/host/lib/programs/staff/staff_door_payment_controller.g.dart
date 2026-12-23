// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_door_payment_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(staffDoorPaymentController)
final staffDoorPaymentControllerProvider = StaffDoorPaymentControllerFamily._();

final class StaffDoorPaymentControllerProvider
    extends
        $FunctionalProvider<
          StaffDoorPaymentController,
          StaffDoorPaymentController,
          StaffDoorPaymentController
        >
    with $Provider<StaffDoorPaymentController> {
  StaffDoorPaymentControllerProvider._({
    required StaffDoorPaymentControllerFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'staffDoorPaymentControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$staffDoorPaymentControllerHash();

  @override
  String toString() {
    return r'staffDoorPaymentControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<StaffDoorPaymentController> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  StaffDoorPaymentController create(Ref ref) {
    final argument = this.argument as (String, String);
    return staffDoorPaymentController(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StaffDoorPaymentController value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StaffDoorPaymentController>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StaffDoorPaymentControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$staffDoorPaymentControllerHash() =>
    r'6254ccf1ea2ebf42e7fbc211b4c8594767c49f0c';

final class StaffDoorPaymentControllerFamily extends $Family
    with
        $FunctionalFamilyOverride<
          StaffDoorPaymentController,
          (String, String)
        > {
  StaffDoorPaymentControllerFamily._()
    : super(
        retry: null,
        name: r'staffDoorPaymentControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  StaffDoorPaymentControllerProvider call(
    String programId,
    String functionId,
  ) => StaffDoorPaymentControllerProvider._(
    argument: (programId, functionId),
    from: this,
  );

  @override
  String toString() => r'staffDoorPaymentControllerProvider';
}
