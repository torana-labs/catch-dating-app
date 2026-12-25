// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_venue_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Saves the place of an event as one of the organizer's venues, so the next
/// event can start from it.
///
/// @feature saved-venues

@ProviderFor(SavedVenueController)
final savedVenueControllerProvider = SavedVenueControllerProvider._();

/// Saves the place of an event as one of the organizer's venues, so the next
/// event can start from it.
///
/// @feature saved-venues
final class SavedVenueControllerProvider
    extends $NotifierProvider<SavedVenueController, void> {
  /// Saves the place of an event as one of the organizer's venues, so the next
  /// event can start from it.
  ///
  /// @feature saved-venues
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
    r'0741a817298bf95574d99179a369fb4bb88f3bde';

/// Saves the place of an event as one of the organizer's venues, so the next
/// event can start from it.
///
/// @feature saved-venues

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
