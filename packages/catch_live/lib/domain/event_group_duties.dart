import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_parsing.dart';

/// One checked-in guest of a group. [visit] is null when the event's format
/// has no closing sweep.
final class EventGroupDutyGuest {
  const EventGroupDutyGuest._(this.attendeeId, this.displayName, this.visit);

  final String attendeeId, displayName;
  final EventAssistanceAccountabilityView? visit;
}

/// One group the signed-in staff member looks after, with only what their
/// duty needs.
final class EventGroupDuty {
  const EventGroupDuty._({
    required this.scope,
    required this.label,
    required this.duty,
    required this.validUntil,
    required this.progress,
    required this.checkpoint,
    required this.guests,
  });

  factory EventGroupDuty._parse(
    Object? raw, {
    required String organizerId,
    required String eventId,
    required String actorUid,
  }) {
    final map = assistanceObject(raw, {
      'groupId',
      'label',
      'duty',
      'validUntil',
      'progress',
      'checkpoint',
      'guests',
    });
    final scope = EventAssistanceGroupScope(
      organizerId: organizerId,
      eventId: eventId,
      groupId: assistanceId(map['groupId']),
      asStaff: true,
    );
    final guests = map['guests'];
    if (guests is! List<Object?>) {
      throw const FormatException('Invalid group guests.');
    }
    return EventGroupDuty._(
      scope: scope,
      label: map['label'] == null ? null : assistanceText(map['label'], 240),
      duty: assistanceEnum(AssistanceGroupDuty.values, map['duty']),
      validUntil: assistanceInteger(map['validUntil']),
      progress: EventAssistanceGroupProgressResult.fromCallableData(
        map['progress'],
        expectedScope: scope,
        expectedActorUid: actorUid,
      ).view,
      checkpoint: map['checkpoint'] == null
          ? null
          : _checkpoint(map['checkpoint'], scope),
      guests: List.unmodifiable([
        for (final guest in guests) _guest(guest, scope),
      ]),
    );
  }

  final EventAssistanceGroupScope scope;

  /// The pace group's name; null for the whole event.
  final String? label;
  final AssistanceGroupDuty duty;
  final int validUntil;
  final EventAssistanceGroupProgressView progress;

  /// The recorded departure's checkpoint, when it goes to one.
  final EventAssistanceCheckpointView? checkpoint;
  final List<EventGroupDutyGuest> guests;

  bool allows(AssistanceGroupPermission permission) =>
      duty.permissions.contains(permission);
}

/// The signed-in staff member's own live groups at one event. The server
/// chooses the groups; nothing here names another one.
final class EventGroupDuties {
  const EventGroupDuties._({
    required this.eventTitle,
    required this.eventEndsAt,
    required this.serverTime,
    required this.groups,
  });

  factory EventGroupDuties.fromCallableData(
    Object? raw, {
    required String organizerId,
    required String eventId,
    required String actorUid,
  }) {
    final map = assistanceObject(raw, {
      'context',
      'eventTitle',
      'eventEndsAt',
      'serverTime',
      'groups',
    });
    final event = assistanceObject(map['context'], {
      'mode',
      'organizerId',
      'eventId',
    });
    final groups = map['groups'];
    if (event['mode'] != 'live' ||
        event['organizerId'] != organizerId ||
        event['eventId'] != eventId ||
        groups is! List<Object?> ||
        groups.isEmpty) {
      throw const FormatException('Invalid group duties.');
    }
    return EventGroupDuties._(
      eventTitle: map['eventTitle'] == null
          ? null
          : assistanceText(map['eventTitle'], 240),
      eventEndsAt: DateTime.fromMillisecondsSinceEpoch(
        assistanceInteger(map['eventEndsAt']),
      ),
      serverTime: assistanceInteger(map['serverTime']),
      groups: List.unmodifiable([
        for (final group in groups)
          EventGroupDuty._parse(
            group,
            organizerId: organizerId,
            eventId: eventId,
            actorUid: actorUid,
          ),
      ]),
    );
  }

  final String? eventTitle;
  final DateTime eventEndsAt;
  final int serverTime;
  final List<EventGroupDuty> groups;

  /// The live duty for [scope]'s group; null once it ended.
  EventGroupDuty? group(EventAssistanceGroupScope scope) =>
      groups.where((group) => group.scope == scope).firstOrNull;
}

EventAssistanceCheckpointView _checkpoint(
  Object? raw,
  EventAssistanceGroupScope group,
) {
  final view = assistanceObject(assistanceObject(raw)['view']);
  return EventAssistanceCheckpointResult.fromCallableData(
    raw,
    expectedScope: EventAssistanceCheckpointScope(
      group: group,
      checkpoint: AssistanceAccountabilityCheckpoint(
        checkpointId: assistanceText(view['checkpointId']),
        progressRevision: assistanceInteger(view['progressRevision']),
      ),
    ),
  ).view;
}

EventGroupDutyGuest _guest(Object? raw, EventAssistanceGroupScope group) {
  final map = assistanceObject(raw, {
    'attendeeId',
    'displayName',
    'accountability',
  });
  final attendeeId = assistanceId(map['attendeeId']);
  return EventGroupDutyGuest._(
    attendeeId,
    assistanceText(map['displayName'], 240),
    map['accountability'] == null
        ? null
        : EventAssistanceAccountabilityResult.fromCallableData(
            map['accountability'],
            expectedScope: EventAssistanceAccountabilityScope(
              group: group,
              attendeeId: attendeeId,
            ),
          ).view,
  );
}
