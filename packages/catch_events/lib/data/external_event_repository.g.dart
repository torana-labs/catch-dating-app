// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'external_event_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(externalEventRepository)
final externalEventRepositoryProvider = ExternalEventRepositoryProvider._();

final class ExternalEventRepositoryProvider
    extends
        $FunctionalProvider<
          ExternalEventRepository,
          ExternalEventRepository,
          ExternalEventRepository
        >
    with $Provider<ExternalEventRepository> {
  ExternalEventRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'externalEventRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$externalEventRepositoryHash();

  @$internal
  @override
  $ProviderElement<ExternalEventRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ExternalEventRepository create(Ref ref) {
    return externalEventRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ExternalEventRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ExternalEventRepository>(value),
    );
  }
}

String _$externalEventRepositoryHash() =>
    r'37fa445effc507bf312f11bf824dfb85ab23ca36';
