// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_web_address_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerWebAddressRepository)
final organizerWebAddressRepositoryProvider =
    OrganizerWebAddressRepositoryProvider._();

final class OrganizerWebAddressRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerWebAddressRepository,
          OrganizerWebAddressRepository,
          OrganizerWebAddressRepository
        >
    with $Provider<OrganizerWebAddressRepository> {
  OrganizerWebAddressRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerWebAddressRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerWebAddressRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerWebAddressRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerWebAddressRepository create(Ref ref) {
    return organizerWebAddressRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerWebAddressRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerWebAddressRepository>(
        value,
      ),
    );
  }
}

String _$organizerWebAddressRepositoryHash() =>
    r'd605995876a7e102a7a65840f8d3054d67865e64';

/// One organizer's web address for as long as a screen shows it.

@ProviderFor(OrganizerWebAddressStanding)
final organizerWebAddressStandingProvider =
    OrganizerWebAddressStandingFamily._();

/// One organizer's web address for as long as a screen shows it.
final class OrganizerWebAddressStandingProvider
    extends
        $AsyncNotifierProvider<
          OrganizerWebAddressStanding,
          WebAddressStanding
        > {
  /// One organizer's web address for as long as a screen shows it.
  OrganizerWebAddressStandingProvider._({
    required OrganizerWebAddressStandingFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerWebAddressStandingProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerWebAddressStandingHash();

  @override
  String toString() {
    return r'organizerWebAddressStandingProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OrganizerWebAddressStanding create() => OrganizerWebAddressStanding();

  @override
  bool operator ==(Object other) {
    return other is OrganizerWebAddressStandingProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerWebAddressStandingHash() =>
    r'2694a4a3c5d6c0c1c3e9e5125a6ebe8b1f9ff5d5';

/// One organizer's web address for as long as a screen shows it.

final class OrganizerWebAddressStandingFamily extends $Family
    with
        $ClassFamilyOverride<
          OrganizerWebAddressStanding,
          AsyncValue<WebAddressStanding>,
          WebAddressStanding,
          FutureOr<WebAddressStanding>,
          String
        > {
  OrganizerWebAddressStandingFamily._()
    : super(
        retry: null,
        name: r'organizerWebAddressStandingProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One organizer's web address for as long as a screen shows it.

  OrganizerWebAddressStandingProvider call(String organizerId) =>
      OrganizerWebAddressStandingProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerWebAddressStandingProvider';
}

/// One organizer's web address for as long as a screen shows it.

abstract class _$OrganizerWebAddressStanding
    extends $AsyncNotifier<WebAddressStanding> {
  late final _$args = ref.$arg as String;
  String get organizerId => _$args;

  FutureOr<WebAddressStanding> build(String organizerId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<WebAddressStanding>, WebAddressStanding>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<WebAddressStanding>, WebAddressStanding>,
              AsyncValue<WebAddressStanding>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
