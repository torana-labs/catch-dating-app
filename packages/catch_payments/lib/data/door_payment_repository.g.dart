// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'door_payment_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(doorPaymentRepository)
final doorPaymentRepositoryProvider = DoorPaymentRepositoryProvider._();

final class DoorPaymentRepositoryProvider
    extends
        $FunctionalProvider<
          DoorPaymentRepository,
          DoorPaymentRepository,
          DoorPaymentRepository
        >
    with $Provider<DoorPaymentRepository> {
  DoorPaymentRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'doorPaymentRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$doorPaymentRepositoryHash();

  @$internal
  @override
  $ProviderElement<DoorPaymentRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DoorPaymentRepository create(Ref ref) {
    return doorPaymentRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DoorPaymentRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DoorPaymentRepository>(value),
    );
  }
}

String _$doorPaymentRepositoryHash() =>
    r'fd0f176e8c77c313e3cde2cf7070b25bf9cebd1c';
