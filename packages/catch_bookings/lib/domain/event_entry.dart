import 'package:catch_kernel/event_entry_kind.dart';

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
