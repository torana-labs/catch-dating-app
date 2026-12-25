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
    r'1cd01c9d1202e1019a6f27c77415ba0afb4a5a4b';
