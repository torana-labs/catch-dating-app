// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'door_payment_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where a guest at an [organizerId] event priced in [currency] sends a
/// transfer, from the organizer's event defaults; null while that is being
/// read, when none is saved or on, or when it is for another currency. Only
/// managers may read those defaults, so only their door asks.

@ProviderFor(doorPayee)
final doorPayeeProvider = DoorPayeeFamily._();

/// Where a guest at an [organizerId] event priced in [currency] sends a
/// transfer, from the organizer's event defaults; null while that is being
/// read, when none is saved or on, or when it is for another currency. Only
/// managers may read those defaults, so only their door asks.

final class DoorPayeeProvider
    extends $FunctionalProvider<DoorPayee?, DoorPayee?, DoorPayee?>
    with $Provider<DoorPayee?> {
  /// Where a guest at an [organizerId] event priced in [currency] sends a
  /// transfer, from the organizer's event defaults; null while that is being
  /// read, when none is saved or on, or when it is for another currency. Only
  /// managers may read those defaults, so only their door asks.
  DoorPayeeProvider._({
    required DoorPayeeFamily super.from,
    required ({String organizerId, String currency, String eventName})
    super.argument,
  }) : super(
         retry: null,
         name: r'doorPayeeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$doorPayeeHash();

  @override
  String toString() {
    return r'doorPayeeProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<DoorPayee?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DoorPayee? create(Ref ref) {
    final argument =
        this.argument
            as ({String organizerId, String currency, String eventName});
    return doorPayee(
      ref,
      organizerId: argument.organizerId,
      currency: argument.currency,
      eventName: argument.eventName,
    );
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DoorPayee? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DoorPayee?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DoorPayeeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$doorPayeeHash() => r'8b0d1c696919e7bf9ba937978bd88b79f3b1a285';

/// Where a guest at an [organizerId] event priced in [currency] sends a
/// transfer, from the organizer's event defaults; null while that is being
/// read, when none is saved or on, or when it is for another currency. Only
/// managers may read those defaults, so only their door asks.

final class DoorPayeeFamily extends $Family
    with
        $FunctionalFamilyOverride<
          DoorPayee?,
          ({String organizerId, String currency, String eventName})
        > {
  DoorPayeeFamily._()
    : super(
        retry: null,
        name: r'doorPayeeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Where a guest at an [organizerId] event priced in [currency] sends a
  /// transfer, from the organizer's event defaults; null while that is being
  /// read, when none is saved or on, or when it is for another currency. Only
  /// managers may read those defaults, so only their door asks.

  DoorPayeeProvider call({
    required String organizerId,
    required String currency,
    required String eventName,
  }) => DoorPayeeProvider._(
    argument: (
      organizerId: organizerId,
      currency: currency,
      eventName: eventName,
    ),
    from: this,
  );

  @override
  String toString() => r'doorPayeeProvider';
}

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
