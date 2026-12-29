import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show ManageEventEntryCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_entry_repository.g.dart';

/// A pair or team, as its link shows it: never who is in it.
class EventEntryInvite {
  const EventEntryInvite({
    required this.entryId,
    required this.name,
    required this.openPlaces,
  });

  final String entryId;
  final String name;
  final int openPlaces;
}

/// The caller's own pair or team.
class EventEntryMine extends EventEntryInvite {
  const EventEntryMine({
    required super.entryId,
    required super.name,
    required super.openPlaces,
    required this.memberNames,
  });

  /// Everyone in it, the caller included.
  final List<String> memberNames;
}

/// How guests enter an event, and where the caller stands.
class EventEntryView {
  const EventEntryView({
    required this.kind,
    required this.holdsPlace,
    required this.open,
    this.mine,
    this.invited,
  });

  /// Decodes `ManageEventEntryCallableResponse` strictly.
  factory EventEntryView.fromCallableData(Object? value) {
    if (value case {
      'kind': final String kind,
      'maxMembers': num _,
      'holdsPlace': final bool holdsPlace,
      'open': final bool open,
      'mine': final Object? mine,
      'invited': final Object? invited,
    } when EventEntryKind.values.asNameMap().containsKey(kind)) {
      return EventEntryView(
        kind: EventEntryKind.values.byName(kind),
        holdsPlace: holdsPlace,
        open: open,
        mine: _mine(mine),
        invited: _invite(invited),
      );
    }
    throw const FormatException('Invalid event entry response.');
  }

  final EventEntryKind kind;

  /// Whether the caller has booked.
  final bool holdsPlace;

  /// Whether pairs and teams can still change.
  final bool open;
  final EventEntryMine? mine;

  /// The one a link points to; null when it is gone or closed.
  final EventEntryInvite? invited;
}

EventEntryMine? _mine(Object? value) => switch (value) {
  null => null,
  {
    'entryId': final String entryId,
    'name': final String name,
    'openPlaces': final num openPlaces,
    'memberNames': final List<Object?> memberNames,
  } =>
    EventEntryMine(
      entryId: entryId,
      name: name,
      openPlaces: openPlaces.toInt(),
      memberNames: List.unmodifiable(memberNames.cast<String>()),
    ),
  _ => throw const FormatException('Invalid event entry.'),
};

EventEntryInvite? _invite(Object? value) => switch (value) {
  null => null,
  {
    'entryId': final String entryId,
    'name': final String name,
    'openPlaces': final num openPlaces,
  } =>
    EventEntryInvite(
      entryId: entryId,
      name: name,
      openPlaces: openPlaces.toInt(),
    ),
  _ => throw const FormatException('Invalid event entry invite.'),
};

/// A booked guest's pair or team. The server decides every change.
class EventEntryRepository {
  const EventEntryRepository(this._functions);

  final FirebaseFunctions _functions;

  /// Where the caller stands, and what the link to [entryId] points to.
  Future<EventEntryView> view(String eventId, {String? entryId}) =>
      _manage(eventId, 'view', entryId: entryId);

  /// Starts a pair or team; without a [name] it gets a number.
  Future<EventEntryView> start(String eventId, {String? name}) =>
      _manage(eventId, 'start', name: name);

  Future<EventEntryView> join(String eventId, String entryId) =>
      _manage(eventId, 'join', entryId: entryId);

  Future<EventEntryView> leave(String eventId) => _manage(eventId, 'leave');

  Future<EventEntryView> _manage(
    String eventId,
    String action, {
    String? entryId,
    String? name,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('manageEventEntry')
          .call<Object?>(
            ManageEventEntryCallableRequest(
              eventId: eventId,
              action: action,
              entryId: entryId,
              name: name,
            ).toJson(),
          );
      return EventEntryView.fromCallableData(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: '$action event entry',
      resource: 'eventEntries',
    ),
  );
}

// keepalive: account-free: One Firebase-backed repository instance serves every
// event.
@Riverpod(keepAlive: true)
EventEntryRepository eventEntryRepository(Ref ref) =>
    EventEntryRepository(ref.watch(firebaseFunctionsProvider));
