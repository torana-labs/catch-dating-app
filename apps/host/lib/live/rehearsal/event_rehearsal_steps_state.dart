import 'package:catch_live/domain/event_rehearsal.dart';

/// The guests one practice group takes, as the rehearsal server counts them.
const eventRehearsalGroupSize = 4;

/// How many minutes a practice request for details stays open.
const eventRehearsalDetailsMinutes = 15;

/// The made-up guests with details missing that a host can ask for.
List<EventRehearsalActor> eventRehearsalDetailRequests(
  EventRehearsalBootstrap rehearsal,
) => [
  for (final actor in rehearsal.actors)
    if (actor.requiredData?.missingFields.isNotEmpty ?? false) actor,
];

/// When a request made now closes: in fifteen minutes, or when the event ends.
/// Null when nothing can be asked: before the start or after the end.
DateTime? eventRehearsalDetailsDeadline(EventRehearsalSession session) {
  final end = session.virtualStartedAt?.add(
    Duration(minutes: session.setup.durationMinutes),
  );
  if (end == null || !_underWay(session) || !end.isAfter(session.virtualNow)) {
    return null;
  }
  final soon = session.virtualNow.add(
    const Duration(minutes: eventRehearsalDetailsMinutes),
  );
  return soon.isAfter(end) ? end : soon;
}

/// The made-up guests who can change group: here, taking part and under way.
List<EventRehearsalActor> eventRehearsalGroupChoices(
  EventRehearsalBootstrap rehearsal,
) => [
  if (_underWay(rehearsal.session) && rehearsal.allocationReview != null)
    for (final actor in rehearsal.actors)
      if (!actor.optedOut &&
          !const {
            EventRehearsalActorStatus.noShow,
            EventRehearsalActorStatus.departed,
            EventRehearsalActorStatus.ambiguousClaim,
          }.contains(actor.status))
        actor,
];

/// Whether everyone in [moving] fits at [unitId], and someone really moves.
bool eventRehearsalGroupFits(
  EventRehearsalBootstrap rehearsal, {
  required Set<String> moving,
  required String? unitId,
}) {
  if (unitId == null || moving.isEmpty) return false;
  final staying = rehearsal.actors.where(
    (actor) => actor.layoutUnitId == unitId && !moving.contains(actor.actorId),
  );
  final changes = rehearsal.actors.any(
    (actor) => moving.contains(actor.actorId) && actor.layoutUnitId != unitId,
  );
  return changes && staying.length + moving.length <= eventRehearsalGroupSize;
}

bool _underWay(EventRehearsalSession session) =>
    session.status == EventRehearsalStatus.running ||
    session.status == EventRehearsalStatus.paused;
