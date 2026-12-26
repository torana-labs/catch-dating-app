// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_customers_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostCustomersController)
final hostCustomersControllerProvider = HostCustomersControllerProvider._();

final class HostCustomersControllerProvider
    extends
        $FunctionalProvider<
          HostCustomersController,
          HostCustomersController,
          HostCustomersController
        >
    with $Provider<HostCustomersController> {
  HostCustomersControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostCustomersControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostCustomersControllerHash();

  @$internal
  @override
  $ProviderElement<HostCustomersController> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostCustomersController create(Ref ref) {
    return hostCustomersController(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostCustomersController value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostCustomersController>(value),
    );
  }
}

String _$hostCustomersControllerHash() =>
    r'cf342cd250e96c67b1f5b8df6fba9f447432d2c9';
