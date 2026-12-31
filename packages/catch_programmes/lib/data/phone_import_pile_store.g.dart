// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_import_pile_store.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(phoneImportPileStore)
final phoneImportPileStoreProvider = PhoneImportPileStoreProvider._();

final class PhoneImportPileStoreProvider
    extends
        $FunctionalProvider<
          PhoneImportPileStore,
          PhoneImportPileStore,
          PhoneImportPileStore
        >
    with $Provider<PhoneImportPileStore> {
  PhoneImportPileStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'phoneImportPileStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$phoneImportPileStoreHash();

  @$internal
  @override
  $ProviderElement<PhoneImportPileStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PhoneImportPileStore create(Ref ref) {
    return phoneImportPileStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhoneImportPileStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhoneImportPileStore>(value),
    );
  }
}

String _$phoneImportPileStoreHash() =>
    r'237e4585988337667db07919b437689ba10ee216';

/// The signed-in host's piles on this phone, read again after each change.

@ProviderFor(phoneImportPiles)
final phoneImportPilesProvider = PhoneImportPilesFamily._();

/// The signed-in host's piles on this phone, read again after each change.

final class PhoneImportPilesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<PhoneImportPile>>,
          List<PhoneImportPile>,
          Stream<List<PhoneImportPile>>
        >
    with
        $FutureModifier<List<PhoneImportPile>>,
        $StreamProvider<List<PhoneImportPile>> {
  /// The signed-in host's piles on this phone, read again after each change.
  PhoneImportPilesProvider._({
    required PhoneImportPilesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'phoneImportPilesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$phoneImportPilesHash();

  @override
  String toString() {
    return r'phoneImportPilesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<PhoneImportPile>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<PhoneImportPile>> create(Ref ref) {
    final argument = this.argument as String;
    return phoneImportPiles(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PhoneImportPilesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$phoneImportPilesHash() => r'df751a93f9115217cd379ff6f8b8f66779edc3f8';

/// The signed-in host's piles on this phone, read again after each change.

final class PhoneImportPilesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<PhoneImportPile>>, String> {
  PhoneImportPilesFamily._()
    : super(
        retry: null,
        name: r'phoneImportPilesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The signed-in host's piles on this phone, read again after each change.

  PhoneImportPilesProvider call(String accountId) =>
      PhoneImportPilesProvider._(argument: accountId, from: this);

  @override
  String toString() => r'phoneImportPilesProvider';
}
