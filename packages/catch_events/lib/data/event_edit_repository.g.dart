// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_edit_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventEditRepository)
final eventEditRepositoryProvider = EventEditRepositoryProvider._();

final class EventEditRepositoryProvider
    extends
        $FunctionalProvider<
          EventEditRepository,
          EventEditRepository,
          EventEditRepository
        >
    with $Provider<EventEditRepository> {
  EventEditRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventEditRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventEditRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventEditRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventEditRepository create(Ref ref) {
    return eventEditRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventEditRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventEditRepository>(value),
    );
  }
}

String _$eventEditRepositoryHash() =>
    r'9a4e525fda3a7eef1559d85c826d54e3d6fef1a6';

/// The signed-in host's waiting edits for one organizer, by event, live.

@ProviderFor(organizerEventEdits)
final organizerEventEditsProvider = OrganizerEventEditsFamily._();

/// The signed-in host's waiting edits for one organizer, by event, live.

final class OrganizerEventEditsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, EventEdit>>,
          Map<String, EventEdit>,
          Stream<Map<String, EventEdit>>
        >
    with
        $FutureModifier<Map<String, EventEdit>>,
        $StreamProvider<Map<String, EventEdit>> {
  /// The signed-in host's waiting edits for one organizer, by event, live.
  OrganizerEventEditsProvider._({
    required OrganizerEventEditsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerEventEditsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerEventEditsHash();

  @override
  String toString() {
    return r'organizerEventEditsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Map<String, EventEdit>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, EventEdit>> create(Ref ref) {
    final argument = this.argument as String;
    return organizerEventEdits(ref, organizerId: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerEventEditsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerEventEditsHash() =>
    r'c82e0e1037dab310fdd62d5823ebbb976ca1bb9b';

/// The signed-in host's waiting edits for one organizer, by event, live.

final class OrganizerEventEditsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Map<String, EventEdit>>, String> {
  OrganizerEventEditsFamily._()
    : super(
        retry: null,
        name: r'organizerEventEditsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The signed-in host's waiting edits for one organizer, by event, live.

  OrganizerEventEditsProvider call({required String organizerId}) =>
      OrganizerEventEditsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerEventEditsProvider';
}
