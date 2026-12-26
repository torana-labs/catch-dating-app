// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_venue_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the places an organizer uses again: saves the place of an event, so
/// the next event can start from it, and takes one off the list.

@ProviderFor(SavedVenueController)
final savedVenueControllerProvider = SavedVenueControllerProvider._();

/// Keeps the places an organizer uses again: saves the place of an event, so
/// the next event can start from it, and takes one off the list.
final class SavedVenueControllerProvider
    extends $NotifierProvider<SavedVenueController, void> {
  /// Keeps the places an organizer uses again: saves the place of an event, so
  /// the next event can start from it, and takes one off the list.
  SavedVenueControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'savedVenueControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$savedVenueControllerHash();

  @$internal
  @override
  SavedVenueController create() => SavedVenueController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$savedVenueControllerHash() =>
    r'2d22399c18a754d9f16cf51871dbabc3578cc283';

/// Keeps the places an organizer uses again: saves the place of an event, so
/// the next event can start from it, and takes one off the list.

abstract class _$SavedVenueController extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
