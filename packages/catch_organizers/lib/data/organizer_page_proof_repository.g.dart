// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_page_proof_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerPageProofRepository)
final organizerPageProofRepositoryProvider =
    OrganizerPageProofRepositoryProvider._();

final class OrganizerPageProofRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerPageProofRepository,
          OrganizerPageProofRepository,
          OrganizerPageProofRepository
        >
    with $Provider<OrganizerPageProofRepository> {
  OrganizerPageProofRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerPageProofRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerPageProofRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerPageProofRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerPageProofRepository create(Ref ref) {
    return organizerPageProofRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerPageProofRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerPageProofRepository>(value),
    );
  }
}

String _$organizerPageProofRepositoryHash() =>
    r'9ad02d998ccff749b0b598b8a53580ffc4fc24cb';
