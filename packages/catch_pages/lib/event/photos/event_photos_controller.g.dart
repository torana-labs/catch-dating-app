// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_photos_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// One event's photos for whoever may see them, the same for the host team
/// and for guests: the shared album, picking several photos at once,
/// per-photo upload progress and retry, and showing, removing or reporting
/// one.
///
/// Uploads run one at a time so progress reads in order and a slow network
/// is not split across several files.

@ProviderFor(EventPhotosController)
final eventPhotosControllerProvider = EventPhotosControllerFamily._();

/// One event's photos for whoever may see them, the same for the host team
/// and for guests: the shared album, picking several photos at once,
/// per-photo upload progress and retry, and showing, removing or reporting
/// one.
///
/// Uploads run one at a time so progress reads in order and a slow network
/// is not split across several files.
final class EventPhotosControllerProvider
    extends $AsyncNotifierProvider<EventPhotosController, EventPhotosState> {
  /// One event's photos for whoever may see them, the same for the host team
  /// and for guests: the shared album, picking several photos at once,
  /// per-photo upload progress and retry, and showing, removing or reporting
  /// one.
  ///
  /// Uploads run one at a time so progress reads in order and a slow network
  /// is not split across several files.
  EventPhotosControllerProvider._({
    required EventPhotosControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'eventPhotosControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventPhotosControllerHash();

  @override
  String toString() {
    return r'eventPhotosControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  EventPhotosController create() => EventPhotosController();

  @override
  bool operator ==(Object other) {
    return other is EventPhotosControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventPhotosControllerHash() =>
    r'295c920b838a66745187320cfe1e5cc599000413';

/// One event's photos for whoever may see them, the same for the host team
/// and for guests: the shared album, picking several photos at once,
/// per-photo upload progress and retry, and showing, removing or reporting
/// one.
///
/// Uploads run one at a time so progress reads in order and a slow network
/// is not split across several files.

final class EventPhotosControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          EventPhotosController,
          AsyncValue<EventPhotosState>,
          EventPhotosState,
          FutureOr<EventPhotosState>,
          String
        > {
  EventPhotosControllerFamily._()
    : super(
        retry: null,
        name: r'eventPhotosControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One event's photos for whoever may see them, the same for the host team
  /// and for guests: the shared album, picking several photos at once,
  /// per-photo upload progress and retry, and showing, removing or reporting
  /// one.
  ///
  /// Uploads run one at a time so progress reads in order and a slow network
  /// is not split across several files.

  EventPhotosControllerProvider call(String eventId) =>
      EventPhotosControllerProvider._(argument: eventId, from: this);

  @override
  String toString() => r'eventPhotosControllerProvider';
}

/// One event's photos for whoever may see them, the same for the host team
/// and for guests: the shared album, picking several photos at once,
/// per-photo upload progress and retry, and showing, removing or reporting
/// one.
///
/// Uploads run one at a time so progress reads in order and a slow network
/// is not split across several files.

abstract class _$EventPhotosController
    extends $AsyncNotifier<EventPhotosState> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  FutureOr<EventPhotosState> build(String eventId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<EventPhotosState>, EventPhotosState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<EventPhotosState>, EventPhotosState>,
              AsyncValue<EventPhotosState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
