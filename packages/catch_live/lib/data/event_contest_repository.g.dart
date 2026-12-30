// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_contest_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventContestRepository)
final eventContestRepositoryProvider = EventContestRepositoryProvider._();

final class EventContestRepositoryProvider
    extends
        $FunctionalProvider<
          EventContestRepository,
          EventContestRepository,
          EventContestRepository
        >
    with $Provider<EventContestRepository> {
  EventContestRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventContestRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventContestRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventContestRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventContestRepository create(Ref ref) {
    return eventContestRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventContestRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventContestRepository>(value),
    );
  }
}

String _$eventContestRepositoryHash() =>
    r'c9c7aed09076574e13574bb3d5b2b5828ef5af92';

@ProviderFor(watchEventContestBoard)
final watchEventContestBoardProvider = WatchEventContestBoardFamily._();

final class WatchEventContestBoardProvider
    extends
        $FunctionalProvider<
          AsyncValue<EventContestBoard?>,
          EventContestBoard?,
          Stream<EventContestBoard?>
        >
    with
        $FutureModifier<EventContestBoard?>,
        $StreamProvider<EventContestBoard?> {
  WatchEventContestBoardProvider._({
    required WatchEventContestBoardFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchEventContestBoardProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchEventContestBoardHash();

  @override
  String toString() {
    return r'watchEventContestBoardProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<EventContestBoard?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<EventContestBoard?> create(Ref ref) {
    final argument = this.argument as String;
    return watchEventContestBoard(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchEventContestBoardProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchEventContestBoardHash() =>
    r'236c1c7a5bceef98514e22bb1ae07f7dd20b87e2';

final class WatchEventContestBoardFamily extends $Family
    with $FunctionalFamilyOverride<Stream<EventContestBoard?>, String> {
  WatchEventContestBoardFamily._()
    : super(
        retry: null,
        name: r'watchEventContestBoardProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchEventContestBoardProvider call(String eventId) =>
      WatchEventContestBoardProvider._(argument: eventId, from: this);

  @override
  String toString() => r'watchEventContestBoardProvider';
}

@ProviderFor(watchShownEventContestBoard)
final watchShownEventContestBoardProvider =
    WatchShownEventContestBoardFamily._();

final class WatchShownEventContestBoardProvider
    extends
        $FunctionalProvider<
          AsyncValue<EventContestBoard?>,
          EventContestBoard?,
          Stream<EventContestBoard?>
        >
    with
        $FutureModifier<EventContestBoard?>,
        $StreamProvider<EventContestBoard?> {
  WatchShownEventContestBoardProvider._({
    required WatchShownEventContestBoardFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchShownEventContestBoardProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchShownEventContestBoardHash();

  @override
  String toString() {
    return r'watchShownEventContestBoardProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<EventContestBoard?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<EventContestBoard?> create(Ref ref) {
    final argument = this.argument as String;
    return watchShownEventContestBoard(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchShownEventContestBoardProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchShownEventContestBoardHash() =>
    r'3b4656e8ea94527d6db02361f06c2f2b5cf664f3';

final class WatchShownEventContestBoardFamily extends $Family
    with $FunctionalFamilyOverride<Stream<EventContestBoard?>, String> {
  WatchShownEventContestBoardFamily._()
    : super(
        retry: null,
        name: r'watchShownEventContestBoardProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchShownEventContestBoardProvider call(String eventId) =>
      WatchShownEventContestBoardProvider._(argument: eventId, from: this);

  @override
  String toString() => r'watchShownEventContestBoardProvider';
}

@ProviderFor(watchEventContestMarks)
final watchEventContestMarksProvider = WatchEventContestMarksFamily._();

final class WatchEventContestMarksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<EventContestMark>>,
          List<EventContestMark>,
          Stream<List<EventContestMark>>
        >
    with
        $FutureModifier<List<EventContestMark>>,
        $StreamProvider<List<EventContestMark>> {
  WatchEventContestMarksProvider._({
    required WatchEventContestMarksFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchEventContestMarksProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchEventContestMarksHash();

  @override
  String toString() {
    return r'watchEventContestMarksProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<EventContestMark>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<EventContestMark>> create(Ref ref) {
    final argument = this.argument as String;
    return watchEventContestMarks(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchEventContestMarksProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchEventContestMarksHash() =>
    r'8d3816a25453cd89a93860b9ab48bc45ff90223c';

final class WatchEventContestMarksFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<EventContestMark>>, String> {
  WatchEventContestMarksFamily._()
    : super(
        retry: null,
        name: r'watchEventContestMarksProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchEventContestMarksProvider call(String eventId) =>
      WatchEventContestMarksProvider._(argument: eventId, from: this);

  @override
  String toString() => r'watchEventContestMarksProvider';
}

@ProviderFor(watchEventEntryAttendees)
final watchEventEntryAttendeesProvider = WatchEventEntryAttendeesFamily._();

final class WatchEventEntryAttendeesProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, List<String>>>,
          Map<String, List<String>>,
          Stream<Map<String, List<String>>>
        >
    with
        $FutureModifier<Map<String, List<String>>>,
        $StreamProvider<Map<String, List<String>>> {
  WatchEventEntryAttendeesProvider._({
    required WatchEventEntryAttendeesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchEventEntryAttendeesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchEventEntryAttendeesHash();

  @override
  String toString() {
    return r'watchEventEntryAttendeesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Map<String, List<String>>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, List<String>>> create(Ref ref) {
    final argument = this.argument as String;
    return watchEventEntryAttendees(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchEventEntryAttendeesProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchEventEntryAttendeesHash() =>
    r'018d7460e72e92af3e3ff5e79de2c9a919dbea84';

final class WatchEventEntryAttendeesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Map<String, List<String>>>, String> {
  WatchEventEntryAttendeesFamily._()
    : super(
        retry: null,
        name: r'watchEventEntryAttendeesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchEventEntryAttendeesProvider call(String eventId) =>
      WatchEventEntryAttendeesProvider._(argument: eventId, from: this);

  @override
  String toString() => r'watchEventEntryAttendeesProvider';
}

/// The big screen's link as it stands, read when the host opens it.

@ProviderFor(eventScreenLink)
final eventScreenLinkProvider = EventScreenLinkFamily._();

/// The big screen's link as it stands, read when the host opens it.

final class EventScreenLinkProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, FutureOr<String?>>
    with $FutureModifier<String?>, $FutureProvider<String?> {
  /// The big screen's link as it stands, read when the host opens it.
  EventScreenLinkProvider._({
    required EventScreenLinkFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'eventScreenLinkProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventScreenLinkHash();

  @override
  String toString() {
    return r'eventScreenLinkProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String?> create(Ref ref) {
    final argument = this.argument as String;
    return eventScreenLink(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is EventScreenLinkProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventScreenLinkHash() => r'b22a0a7766b5864ff6d19850f16cac2a116ef515';

/// The big screen's link as it stands, read when the host opens it.

final class EventScreenLinkFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<String?>, String> {
  EventScreenLinkFamily._()
    : super(
        retry: null,
        name: r'eventScreenLinkProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The big screen's link as it stands, read when the host opens it.

  EventScreenLinkProvider call(String eventId) =>
      EventScreenLinkProvider._(argument: eventId, from: this);

  @override
  String toString() => r'eventScreenLinkProvider';
}
