// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_refunds_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerRefundsRepository)
final organizerRefundsRepositoryProvider =
    OrganizerRefundsRepositoryProvider._();

final class OrganizerRefundsRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerRefundsRepository,
          OrganizerRefundsRepository,
          OrganizerRefundsRepository
        >
    with $Provider<OrganizerRefundsRepository> {
  OrganizerRefundsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerRefundsRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerRefundsRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerRefundsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerRefundsRepository create(Ref ref) {
    return organizerRefundsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerRefundsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerRefundsRepository>(value),
    );
  }
}

String _$organizerRefundsRepositoryHash() =>
    r'87d3222d3a42c9fa1648888ae0a14303e4755d90';
