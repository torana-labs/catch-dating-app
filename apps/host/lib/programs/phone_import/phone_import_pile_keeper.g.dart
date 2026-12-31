// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_import_pile_keeper.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Drops every pile on this phone when the host signs out.

@ProviderFor(phoneImportSignOut)
final phoneImportSignOutProvider = PhoneImportSignOutProvider._();

/// Drops every pile on this phone when the host signs out.

final class PhoneImportSignOutProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Drops every pile on this phone when the host signs out.
  PhoneImportSignOutProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'phoneImportSignOutProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$phoneImportSignOutHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return phoneImportSignOut(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$phoneImportSignOutHash() =>
    r'8c5c5f31ea7183387926696f1fede166e5c7d50f';
