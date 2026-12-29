// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_entry_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventEntryRepository)
final eventEntryRepositoryProvider = EventEntryRepositoryProvider._();

final class EventEntryRepositoryProvider
    extends
        $FunctionalProvider<
          EventEntryRepository,
          EventEntryRepository,
          EventEntryRepository
        >
    with $Provider<EventEntryRepository> {
  EventEntryRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventEntryRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventEntryRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventEntryRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventEntryRepository create(Ref ref) {
    return eventEntryRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventEntryRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventEntryRepository>(value),
    );
  }
}

String _$eventEntryRepositoryHash() =>
    r'bf71457dfa85a61f73efb38839cac7147057660e';
