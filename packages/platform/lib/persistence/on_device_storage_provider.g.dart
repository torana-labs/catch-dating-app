// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'on_device_storage_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Opens the storage for what must stay on this device, apart from the
/// command journal because phones leave this one out of their backups. When
/// that cannot be arranged it does not open.
// keepalive: account-free: one database connection per Host app process; what
// is kept in it names its account inside.

@ProviderFor(onDeviceStorage)
final onDeviceStorageProvider = OnDeviceStorageProvider._();

/// Opens the storage for what must stay on this device, apart from the
/// command journal because phones leave this one out of their backups. When
/// that cannot be arranged it does not open.
// keepalive: account-free: one database connection per Host app process; what
// is kept in it names its account inside.

final class OnDeviceStorageProvider
    extends
        $FunctionalProvider<
          CommandJournalStorageOpener,
          CommandJournalStorageOpener,
          CommandJournalStorageOpener
        >
    with $Provider<CommandJournalStorageOpener> {
  /// Opens the storage for what must stay on this device, apart from the
  /// command journal because phones leave this one out of their backups. When
  /// that cannot be arranged it does not open.
  // keepalive: account-free: one database connection per Host app process; what
  // is kept in it names its account inside.
  OnDeviceStorageProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onDeviceStorageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onDeviceStorageHash();

  @$internal
  @override
  $ProviderElement<CommandJournalStorageOpener> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CommandJournalStorageOpener create(Ref ref) {
    return onDeviceStorage(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CommandJournalStorageOpener value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CommandJournalStorageOpener>(value),
    );
  }
}

String _$onDeviceStorageHash() => r'26886562bc34c6b13803321960f51e95e2f35c7e';
