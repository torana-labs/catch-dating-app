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

/// One name in the draw that the caller plays under, with everyone's names.
class EventEntryPlaying {
  const EventEntryPlaying({
    required this.entryId,
    required this.name,
    required this.memberNames,
  });

  final String entryId;
  final String name;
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
    this.playing = const [],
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
      'playing': final List<Object?> playing,
    } when EventEntryKind.values.asNameMap().containsKey(kind)) {
      return EventEntryView(
        kind: EventEntryKind.values.byName(kind),
        holdsPlace: holdsPlace,
        open: open,
        mine: _mine(mine),
        invited: _invite(invited),
        playing: List.unmodifiable(playing.map(_playing)),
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

  /// Who the caller plays for in the draw; empty until there is one. The
  /// draw decides it, never something a guest can type.
  final List<EventEntryPlaying> playing;
}

EventEntryPlaying _playing(Object? value) => switch (value) {
  {
    'entryId': final String entryId,
    'name': final String name,
    'memberNames': final List<Object?> memberNames,
  } =>
    EventEntryPlaying(
      entryId: entryId,
      name: name,
      memberNames: List.unmodifiable(memberNames.cast<String>()),
    ),
  _ => throw const FormatException('Invalid entry in the draw.'),
};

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
