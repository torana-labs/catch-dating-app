import 'package:catch_live/domain/event_assistance_parsing.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';

sealed class EventParticipantIdentity {
  const EventParticipantIdentity();
}

final class EventParticipantUnlinked extends EventParticipantIdentity {
  const EventParticipantUnlinked();
}

final class EventParticipantAmbiguous extends EventParticipantIdentity {
  const EventParticipantAmbiguous();
}

final class EventParticipantLinked extends EventParticipantIdentity {
  const EventParticipantLinked._(this.scope);
  final EventAssistanceGuestScope scope;
}

/// A self-only identity projection, not consent, attendance or write authority.
final class EventParticipantContext {
  const EventParticipantContext._({
    required this.eventId,
    required this.subjectUid,
    required this.serverTime,
    required this.identity,
  });
  final String eventId, subjectUid;
  final int serverTime;
  final EventParticipantIdentity identity;

  /// The identity from the guest's own `guestEventStatuses` row
  /// (`rosterLink`, #2306): the one roster row whose linked uid is the guest,
  /// more than one (ambiguous), or none. A
  /// guest with no row, or a row without a link, is unlinked. [serverTime]
  /// is the app clock when the row was read.
  factory EventParticipantContext.fromStatusRow(
    Map<String, Object?>? row, {
    required String eventId,
    required String subjectUid,
    required int serverTime,
  }) {
    assistanceId(eventId);
    assistanceText(subjectUid, 128);
    if (row != null &&
        (row['eventId'] != eventId || row['uid'] != subjectUid)) {
      throw const FormatException(
        'Event identity belongs to another participant.',
      );
    }
    final link = row?['rosterLink'];
    final EventParticipantIdentity identity;
    if (link == null) {
      identity = const EventParticipantUnlinked();
    } else {
      final raw = assistanceObject(link);
      switch (raw['kind']) {
        case 'linked':
          assistanceObject(raw, {'kind', 'attendeeId'});
          identity = EventParticipantLinked._(
            EventAssistanceGuestScope(
              organizerId: assistanceId(row!['organizerId']),
              eventId: eventId,
              attendeeId: assistanceId(raw['attendeeId']),
            ),
          );
        case 'ambiguous':
          assistanceObject(raw, {'kind'});
          identity = const EventParticipantAmbiguous();
        default:
          throw const FormatException('Unknown event participant identity.');
      }
    }
    return EventParticipantContext._(
      eventId: eventId,
      subjectUid: subjectUid,
      serverTime: serverTime,
      identity: identity,
    );
  }
}
