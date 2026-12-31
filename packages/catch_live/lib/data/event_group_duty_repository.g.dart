// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_group_duty_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventGroupDutyRepository)
final eventGroupDutyRepositoryProvider = EventGroupDutyRepositoryProvider._();

final class EventGroupDutyRepositoryProvider
    extends
        $FunctionalProvider<
          EventGroupDutyRepository,
          EventGroupDutyRepository,
          EventGroupDutyRepository
        >
    with $Provider<EventGroupDutyRepository> {
  EventGroupDutyRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventGroupDutyRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventGroupDutyRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventGroupDutyRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventGroupDutyRepository create(Ref ref) {
    return eventGroupDutyRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventGroupDutyRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventGroupDutyRepository>(value),
    );
  }
}

String _$eventGroupDutyRepositoryHash() =>
    r'd0ea1733b02724565af9bac5863740f63f62236f';

/// The staff member's groups, read again on every return and after each of
/// their own records ([LiveTags.groupDuties]); there is no polling.
///
/// Another provider must listen to it, never watch it: see the freshness
/// table in docs/screen_data_caching.md.

@ProviderFor(EventGroupDutyBoard)
final eventGroupDutyBoardProvider = EventGroupDutyBoardFamily._();

/// The staff member's groups, read again on every return and after each of
/// their own records ([LiveTags.groupDuties]); there is no polling.
///
/// Another provider must listen to it, never watch it: see the freshness
/// table in docs/screen_data_caching.md.
final class EventGroupDutyBoardProvider
    extends
        $AsyncNotifierProvider<
          EventGroupDutyBoard,
          CachedRead<EventGroupDuties>
        > {
  /// The staff member's groups, read again on every return and after each of
  /// their own records ([LiveTags.groupDuties]); there is no polling.
  ///
  /// Another provider must listen to it, never watch it: see the freshness
  /// table in docs/screen_data_caching.md.
  EventGroupDutyBoardProvider._({
    required EventGroupDutyBoardFamily super.from,
    required EventGroupDutyRead super.argument,
  }) : super(
         retry: null,
         name: r'eventGroupDutyBoardProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventGroupDutyBoardHash();

  @override
  String toString() {
    return r'eventGroupDutyBoardProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  EventGroupDutyBoard create() => EventGroupDutyBoard();

  @override
  bool operator ==(Object other) {
    return other is EventGroupDutyBoardProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventGroupDutyBoardHash() =>
    r'bef0090e2985aec5e8f613194010597ded1f0850';

/// The staff member's groups, read again on every return and after each of
/// their own records ([LiveTags.groupDuties]); there is no polling.
///
/// Another provider must listen to it, never watch it: see the freshness
/// table in docs/screen_data_caching.md.

final class EventGroupDutyBoardFamily extends $Family
    with
        $ClassFamilyOverride<
          EventGroupDutyBoard,
          AsyncValue<CachedRead<EventGroupDuties>>,
          CachedRead<EventGroupDuties>,
          FutureOr<CachedRead<EventGroupDuties>>,
          EventGroupDutyRead
        > {
  EventGroupDutyBoardFamily._()
    : super(
        retry: null,
        name: r'eventGroupDutyBoardProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The staff member's groups, read again on every return and after each of
  /// their own records ([LiveTags.groupDuties]); there is no polling.
  ///
  /// Another provider must listen to it, never watch it: see the freshness
  /// table in docs/screen_data_caching.md.

  EventGroupDutyBoardProvider call(EventGroupDutyRead read) =>
      EventGroupDutyBoardProvider._(argument: read, from: this);

  @override
  String toString() => r'eventGroupDutyBoardProvider';
}

/// The staff member's groups, read again on every return and after each of
/// their own records ([LiveTags.groupDuties]); there is no polling.
///
/// Another provider must listen to it, never watch it: see the freshness
/// table in docs/screen_data_caching.md.

abstract class _$EventGroupDutyBoard
    extends $AsyncNotifier<CachedRead<EventGroupDuties>> {
  late final _$args = ref.$arg as EventGroupDutyRead;
  EventGroupDutyRead get read => _$args;

  FutureOr<CachedRead<EventGroupDuties>> build(EventGroupDutyRead read);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<CachedRead<EventGroupDuties>>,
              CachedRead<EventGroupDuties>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<CachedRead<EventGroupDuties>>,
                CachedRead<EventGroupDuties>
              >,
              AsyncValue<CachedRead<EventGroupDuties>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
