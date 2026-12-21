// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_key_connection_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerKeyConnectionRepository)
final organizerKeyConnectionRepositoryProvider =
    OrganizerKeyConnectionRepositoryProvider._();

final class OrganizerKeyConnectionRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerKeyConnectionRepository,
          OrganizerKeyConnectionRepository,
          OrganizerKeyConnectionRepository
        >
    with $Provider<OrganizerKeyConnectionRepository> {
  OrganizerKeyConnectionRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerKeyConnectionRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerKeyConnectionRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerKeyConnectionRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerKeyConnectionRepository create(Ref ref) {
    return organizerKeyConnectionRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerKeyConnectionRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerKeyConnectionRepository>(
        value,
      ),
    );
  }
}

String _$organizerKeyConnectionRepositoryHash() =>
    r'000066e05a44ce358d10b421fd8b4a199c35a4c0';
