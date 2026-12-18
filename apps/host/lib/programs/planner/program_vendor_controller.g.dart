// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_vendor_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The car vendor command the vendor page runs: `upsertTransportVendor`.

@ProviderFor(HostProgramVendorCommands)
final hostProgramVendorCommandsProvider = HostProgramVendorCommandsProvider._();

/// The car vendor command the vendor page runs: `upsertTransportVendor`.
final class HostProgramVendorCommandsProvider
    extends $NotifierProvider<HostProgramVendorCommands, void> {
  /// The car vendor command the vendor page runs: `upsertTransportVendor`.
  HostProgramVendorCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostProgramVendorCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostProgramVendorCommandsHash();

  @$internal
  @override
  HostProgramVendorCommands create() => HostProgramVendorCommands();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostProgramVendorCommandsHash() =>
    r'8d950867f761351483601b106566c0d3f3d099a7';

/// The car vendor command the vendor page runs: `upsertTransportVendor`.

abstract class _$HostProgramVendorCommands extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
