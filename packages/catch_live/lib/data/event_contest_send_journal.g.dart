// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_contest_send_journal.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventContestSendJournal)
final eventContestSendJournalProvider = EventContestSendJournalProvider._();

final class EventContestSendJournalProvider
    extends
        $FunctionalProvider<
          EventContestSendJournal,
          EventContestSendJournal,
          EventContestSendJournal
        >
    with $Provider<EventContestSendJournal> {
  EventContestSendJournalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventContestSendJournalProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventContestSendJournalHash();

  @$internal
  @override
  $ProviderElement<EventContestSendJournal> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventContestSendJournal create(Ref ref) {
    return eventContestSendJournal(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventContestSendJournal value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventContestSendJournal>(value),
    );
  }
}

String _$eventContestSendJournalHash() =>
    r'28c81d40c68b7fe39427fc84461c6f4a2e148879';
