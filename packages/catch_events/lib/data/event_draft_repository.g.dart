// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_draft_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventDraftRepository)
final eventDraftRepositoryProvider = EventDraftRepositoryProvider._();

final class EventDraftRepositoryProvider
    extends
        $FunctionalProvider<
          EventDraftRepository,
          EventDraftRepository,
          EventDraftRepository
        >
    with $Provider<EventDraftRepository> {
  EventDraftRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventDraftRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventDraftRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventDraftRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventDraftRepository create(Ref ref) {
    return eventDraftRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventDraftRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventDraftRepository>(value),
    );
  }
}

String _$eventDraftRepositoryHash() =>
    r'66043fdd42c4e0502f24e00290d40e04a33b9cbc';

/// The signed-in host's drafts for one organizer, newest first, live: a draft
/// saved or finished in Create shows on the lists behind it.

@ProviderFor(organizerEventDrafts)
final organizerEventDraftsProvider = OrganizerEventDraftsFamily._();

/// The signed-in host's drafts for one organizer, newest first, live: a draft
/// saved or finished in Create shows on the lists behind it.

final class OrganizerEventDraftsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<EventDraft>>,
          List<EventDraft>,
          Stream<List<EventDraft>>
        >
    with $FutureModifier<List<EventDraft>>, $StreamProvider<List<EventDraft>> {
  /// The signed-in host's drafts for one organizer, newest first, live: a draft
  /// saved or finished in Create shows on the lists behind it.
  OrganizerEventDraftsProvider._({
    required OrganizerEventDraftsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerEventDraftsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerEventDraftsHash();

  @override
  String toString() {
    return r'organizerEventDraftsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<EventDraft>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<EventDraft>> create(Ref ref) {
    final argument = this.argument as String;
    return organizerEventDrafts(ref, organizerId: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerEventDraftsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerEventDraftsHash() =>
    r'fac010873a269dad5902448bb10d4c760f9f7246';

/// The signed-in host's drafts for one organizer, newest first, live: a draft
/// saved or finished in Create shows on the lists behind it.

final class OrganizerEventDraftsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<EventDraft>>, String> {
  OrganizerEventDraftsFamily._()
    : super(
        retry: null,
        name: r'organizerEventDraftsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The signed-in host's drafts for one organizer, newest first, live: a draft
  /// saved or finished in Create shows on the lists behind it.

  OrganizerEventDraftsProvider call({required String organizerId}) =>
      OrganizerEventDraftsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerEventDraftsProvider';
}
