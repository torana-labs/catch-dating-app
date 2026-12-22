// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_page_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerPageRepository)
final organizerPageRepositoryProvider = OrganizerPageRepositoryProvider._();

final class OrganizerPageRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerPageRepository,
          OrganizerPageRepository,
          OrganizerPageRepository
        >
    with $Provider<OrganizerPageRepository> {
  OrganizerPageRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerPageRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerPageRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerPageRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerPageRepository create(Ref ref) {
    return organizerPageRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerPageRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerPageRepository>(value),
    );
  }
}

String _$organizerPageRepositoryHash() =>
    r'0dbdc483d6bf8e1a8d3c2e2838615ae301103233';

@ProviderFor(watchOrganizerPage)
final watchOrganizerPageProvider = WatchOrganizerPageFamily._();

final class WatchOrganizerPageProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrganizerPage?>,
          OrganizerPage?,
          Stream<OrganizerPage?>
        >
    with $FutureModifier<OrganizerPage?>, $StreamProvider<OrganizerPage?> {
  WatchOrganizerPageProvider._({
    required WatchOrganizerPageFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchOrganizerPageProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchOrganizerPageHash();

  @override
  String toString() {
    return r'watchOrganizerPageProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<OrganizerPage?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<OrganizerPage?> create(Ref ref) {
    final argument = this.argument as String;
    return watchOrganizerPage(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchOrganizerPageProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchOrganizerPageHash() =>
    r'47f59c1e919547c69768e9c17589eced285d6549';

final class WatchOrganizerPageFamily extends $Family
    with $FunctionalFamilyOverride<Stream<OrganizerPage?>, String> {
  WatchOrganizerPageFamily._()
    : super(
        retry: null,
        name: r'watchOrganizerPageProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchOrganizerPageProvider call(String organizerId) =>
      WatchOrganizerPageProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'watchOrganizerPageProvider';
}

/// Read each time the preview opens, so it shows the page as it is now.

@ProviderFor(organizerPagePreview)
final organizerPagePreviewProvider = OrganizerPagePreviewFamily._();

/// Read each time the preview opens, so it shows the page as it is now.

final class OrganizerPagePreviewProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrganizerPage?>,
          OrganizerPage?,
          FutureOr<OrganizerPage?>
        >
    with $FutureModifier<OrganizerPage?>, $FutureProvider<OrganizerPage?> {
  /// Read each time the preview opens, so it shows the page as it is now.
  OrganizerPagePreviewProvider._({
    required OrganizerPagePreviewFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerPagePreviewProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerPagePreviewHash();

  @override
  String toString() {
    return r'organizerPagePreviewProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<OrganizerPage?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OrganizerPage?> create(Ref ref) {
    final argument = this.argument as String;
    return organizerPagePreview(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerPagePreviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerPagePreviewHash() =>
    r'e203cc21bf2dc1a64716d8b35e0927f25659bbbb';

/// Read each time the preview opens, so it shows the page as it is now.

final class OrganizerPagePreviewFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<OrganizerPage?>, String> {
  OrganizerPagePreviewFamily._()
    : super(
        retry: null,
        name: r'organizerPagePreviewProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Read each time the preview opens, so it shows the page as it is now.

  OrganizerPagePreviewProvider call(String organizerId) =>
      OrganizerPagePreviewProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerPagePreviewProvider';
}
