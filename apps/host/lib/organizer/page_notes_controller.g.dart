// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'page_notes_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The notes on the organizer's page. What changed comes back with the
/// organizer, so this holds nothing.

@ProviderFor(OrganizerPageNotesController)
final organizerPageNotesControllerProvider =
    OrganizerPageNotesControllerProvider._();

/// The notes on the organizer's page. What changed comes back with the
/// organizer, so this holds nothing.
final class OrganizerPageNotesControllerProvider
    extends $NotifierProvider<OrganizerPageNotesController, void> {
  /// The notes on the organizer's page. What changed comes back with the
  /// organizer, so this holds nothing.
  OrganizerPageNotesControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerPageNotesControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerPageNotesControllerHash();

  @$internal
  @override
  OrganizerPageNotesController create() => OrganizerPageNotesController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$organizerPageNotesControllerHash() =>
    r'1ed8427f675047f7bcbbff34915612c6cf484954';

/// The notes on the organizer's page. What changed comes back with the
/// organizer, so this holds nothing.

abstract class _$OrganizerPageNotesController extends $Notifier<void> {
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
