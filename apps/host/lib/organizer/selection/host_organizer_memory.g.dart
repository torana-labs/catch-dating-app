// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_organizer_memory.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostOrganizerMemory)
final hostOrganizerMemoryProvider = HostOrganizerMemoryProvider._();

final class HostOrganizerMemoryProvider
    extends
        $FunctionalProvider<
          HostOrganizerMemory,
          HostOrganizerMemory,
          HostOrganizerMemory
        >
    with $Provider<HostOrganizerMemory> {
  HostOrganizerMemoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostOrganizerMemoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostOrganizerMemoryHash();

  @$internal
  @override
  $ProviderElement<HostOrganizerMemory> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostOrganizerMemory create(Ref ref) {
    return hostOrganizerMemory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostOrganizerMemory value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostOrganizerMemory>(value),
    );
  }
}

String _$hostOrganizerMemoryHash() =>
    r'2214876ba1506daf6479cc755aa358cf1b4afc56';
