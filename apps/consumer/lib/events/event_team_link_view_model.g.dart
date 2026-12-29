// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_team_link_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The event a team link names, or null when it is gone. The link names no
/// organizer, and the event's page needs one.

@ProviderFor(eventTeamLink)
final eventTeamLinkProvider = EventTeamLinkFamily._();

/// The event a team link names, or null when it is gone. The link names no
/// organizer, and the event's page needs one.

final class EventTeamLinkProvider
    extends $FunctionalProvider<AsyncValue<Event?>, Event?, FutureOr<Event?>>
    with $FutureModifier<Event?>, $FutureProvider<Event?> {
  /// The event a team link names, or null when it is gone. The link names no
  /// organizer, and the event's page needs one.
  EventTeamLinkProvider._({
    required EventTeamLinkFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'eventTeamLinkProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventTeamLinkHash();

  @override
  String toString() {
    return r'eventTeamLinkProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Event?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Event?> create(Ref ref) {
    final argument = this.argument as String;
    return eventTeamLink(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is EventTeamLinkProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventTeamLinkHash() => r'9dd68a0a9502d161ce5175cc303316a6ba26e116';

/// The event a team link names, or null when it is gone. The link names no
/// organizer, and the event's page needs one.

final class EventTeamLinkFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Event?>, String> {
  EventTeamLinkFamily._()
    : super(
        retry: null,
        name: r'eventTeamLinkProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The event a team link names, or null when it is gone. The link names no
  /// organizer, and the event's page needs one.

  EventTeamLinkProvider call(String eventId) =>
      EventTeamLinkProvider._(argument: eventId, from: this);

  @override
  String toString() => r'eventTeamLinkProvider';
}
