// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_assistance_group_staff_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventAssistanceGroupStaffRepository)
final eventAssistanceGroupStaffRepositoryProvider =
    EventAssistanceGroupStaffRepositoryProvider._();

final class EventAssistanceGroupStaffRepositoryProvider
    extends
        $FunctionalProvider<
          EventAssistanceGroupStaffRepository,
          EventAssistanceGroupStaffRepository,
          EventAssistanceGroupStaffRepository
        >
    with $Provider<EventAssistanceGroupStaffRepository> {
  EventAssistanceGroupStaffRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventAssistanceGroupStaffRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$eventAssistanceGroupStaffRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventAssistanceGroupStaffRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventAssistanceGroupStaffRepository create(Ref ref) {
    return eventAssistanceGroupStaffRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventAssistanceGroupStaffRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventAssistanceGroupStaffRepository>(
        value,
      ),
    );
  }
}

String _$eventAssistanceGroupStaffRepositoryHash() =>
    r'b67c8bc4b412389d62243468453a5d5fdd024e1e';

/// The event's group staff as its managers read them.

@ProviderFor(eventGroupStaff)
final eventGroupStaffProvider = EventGroupStaffFamily._();

/// The event's group staff as its managers read them.

final class EventGroupStaffProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<EventGroupStaffDuty>>,
          List<EventGroupStaffDuty>,
          Stream<List<EventGroupStaffDuty>>
        >
    with
        $FutureModifier<List<EventGroupStaffDuty>>,
        $StreamProvider<List<EventGroupStaffDuty>> {
  /// The event's group staff as its managers read them.
  EventGroupStaffProvider._({
    required EventGroupStaffFamily super.from,
    required ({String organizerId, String eventId}) super.argument,
  }) : super(
         retry: null,
         name: r'eventGroupStaffProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventGroupStaffHash();

  @override
  String toString() {
    return r'eventGroupStaffProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<List<EventGroupStaffDuty>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<EventGroupStaffDuty>> create(Ref ref) {
    final argument = this.argument as ({String organizerId, String eventId});
    return eventGroupStaff(
      ref,
      organizerId: argument.organizerId,
      eventId: argument.eventId,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EventGroupStaffProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventGroupStaffHash() => r'22c2c36245b7c5e8a57579e2f8d884052b77e651';

/// The event's group staff as its managers read them.

final class EventGroupStaffFamily extends $Family
    with
        $FunctionalFamilyOverride<
          Stream<List<EventGroupStaffDuty>>,
          ({String organizerId, String eventId})
        > {
  EventGroupStaffFamily._()
    : super(
        retry: null,
        name: r'eventGroupStaffProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The event's group staff as its managers read them.

  EventGroupStaffProvider call({
    required String organizerId,
    required String eventId,
  }) => EventGroupStaffProvider._(
    argument: (organizerId: organizerId, eventId: eventId),
    from: this,
  );

  @override
  String toString() => r'eventGroupStaffProvider';
}
