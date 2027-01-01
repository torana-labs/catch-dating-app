// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_entry_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A booked guest's pair or team, and the one a link invited them to
/// ([invitedTo]). Every change answers with the new state, so nothing reads it
/// twice. [booked] is part of the key because a booking changes the answer.

@ProviderFor(EventEntryController)
final eventEntryControllerProvider = EventEntryControllerFamily._();

/// A booked guest's pair or team, and the one a link invited them to
/// ([invitedTo]). Every change answers with the new state, so nothing reads it
/// twice. [booked] is part of the key because a booking changes the answer.
final class EventEntryControllerProvider
    extends $AsyncNotifierProvider<EventEntryController, EventEntryView> {
  /// A booked guest's pair or team, and the one a link invited them to
  /// ([invitedTo]). Every change answers with the new state, so nothing reads it
  /// twice. [booked] is part of the key because a booking changes the answer.
  EventEntryControllerProvider._({
    required EventEntryControllerFamily super.from,
    required (String, {bool booked, String? invitedTo}) super.argument,
  }) : super(
         retry: _noEntryRetry,
         name: r'eventEntryControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventEntryControllerHash();

  @override
  String toString() {
    return r'eventEntryControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  EventEntryController create() => EventEntryController();

  @override
  bool operator ==(Object other) {
    return other is EventEntryControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventEntryControllerHash() =>
    r'9fa7359f2b8f18e286b57734435a8c9f8aef9e10';

/// A booked guest's pair or team, and the one a link invited them to
/// ([invitedTo]). Every change answers with the new state, so nothing reads it
/// twice. [booked] is part of the key because a booking changes the answer.

final class EventEntryControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          EventEntryController,
          AsyncValue<EventEntryView>,
          EventEntryView,
          FutureOr<EventEntryView>,
          (String, {bool booked, String? invitedTo})
        > {
  EventEntryControllerFamily._()
    : super(
        retry: _noEntryRetry,
        name: r'eventEntryControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A booked guest's pair or team, and the one a link invited them to
  /// ([invitedTo]). Every change answers with the new state, so nothing reads it
  /// twice. [booked] is part of the key because a booking changes the answer.

  EventEntryControllerProvider call(
    String eventId, {
    required bool booked,
    String? invitedTo,
  }) => EventEntryControllerProvider._(
    argument: (eventId, booked: booked, invitedTo: invitedTo),
    from: this,
  );

  @override
  String toString() => r'eventEntryControllerProvider';
}

/// A booked guest's pair or team, and the one a link invited them to
/// ([invitedTo]). Every change answers with the new state, so nothing reads it
/// twice. [booked] is part of the key because a booking changes the answer.

abstract class _$EventEntryController extends $AsyncNotifier<EventEntryView> {
  late final _$args = ref.$arg as (String, {bool booked, String? invitedTo});
  String get eventId => _$args.$1;
  bool get booked => _$args.booked;
  String? get invitedTo => _$args.invitedTo;

  FutureOr<EventEntryView> build(
    String eventId, {
    required bool booked,
    String? invitedTo,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<EventEntryView>, EventEntryView>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<EventEntryView>, EventEntryView>,
              AsyncValue<EventEntryView>,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () =>
          build(_$args.$1, booked: _$args.booked, invitedTo: _$args.invitedTo),
    );
  }
}
