import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_standings.dart';

/// The teams and tables points add up for: the placed groups, and the
/// arrival groups of the guests who are here.
List<EventSuccessOutcomeUnit> eventSuccessHostOutcomeUnits({
  required List<EventSuccessAssignment> assignments,
  required List<EventAttendee> operationalAttendees,
}) {
  final units = <String, EventSuccessOutcomeUnit>{};
  final unitLabels = <String>{};
  for (final assignment in assignments) {
    final unitKey = assignment.unitIndex?.toString() ?? assignment.label;
    final label = _boundedOutcomeLabel(
      assignment.unitLabel ?? assignment.label,
    );
    units.putIfAbsent(
      unitKey,
      () => EventSuccessOutcomeUnit(
        id: _safeOutcomeUnitId('${assignment.moduleId}_unit_$unitKey'),
        label: label,
      ),
    );
    unitLabels.add(_normalizedOutcomeLabelKey(label));
  }
  for (final attendee in operationalAttendees) {
    if (!attendee.isCheckedIn) continue;
    final arrivalGroup = attendee.arrivalGroup;
    if (arrivalGroup == null) continue;
    final label = _boundedOutcomeLabel(arrivalGroup);
    final labelKey = _normalizedOutcomeLabelKey(label);
    if (labelKey.isEmpty || !unitLabels.add(labelKey)) continue;
    units['arrival_group_$labelKey'] = EventSuccessOutcomeUnit(
      id: _safeOutcomeUnitId('arrival_group_$labelKey'),
      label: label,
    );
  }
  return units.values.toList()..sort((a, b) => a.label.compareTo(b.label));
}

/// The sides on court in one round, by court. In a one-on-one game each
/// player is a side; in doubles a partnership is, and both partners take
/// the points it scores. Each player keeps one id all night, so points add
/// up while partners change. [names] are the guests' names by account.
List<HostLiveScoreSide> eventSuccessHostCourtSides({
  required int roundIndex,
  required List<EventSuccessAssignment> rotationAssignments,
  required Map<String, String> names,
}) {
  final sides = <String, HostLiveScoreSide>{};
  EventSuccessOutcomeUnit player(String uid) => EventSuccessOutcomeUnit(
    // Account deletion finds a player's points by this id.
    id: _safeOutcomeUnitId('player_$uid'),
    label: _boundedOutcomeLabel(names[uid] ?? 'Guest'),
  );
  for (final assignment in rotationAssignments) {
    for (final slot in assignment.rotationSlots) {
      if (slot.roundIndex != roundIndex) continue;
      final uids = [assignment.uid, if (slot.isDoubles) slot.peerUid]..sort();
      final players = [for (final uid in uids) player(uid)];
      sides.putIfAbsent(
        uids.join(' '),
        () => HostLiveScoreSide(
          id: players.map((unit) => unit.id).join('+'),
          label: players.map((unit) => unit.label).join(' + '),
          units: players,
          courtIndex: slot.courtIndex ?? slot.unitIndex,
        ),
      );
    }
  }
  return sides.values.toList()..sort((a, b) {
    final byCourt = (a.courtIndex ?? 1 << 20).compareTo(
      b.courtIndex ?? 1 << 20,
    );
    return byCourt != 0 ? byCourt : a.label.compareTo(b.label);
  });
}

String _safeOutcomeUnitId(String value) {
  final normalized = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final safe = normalized.isEmpty ? 'unit' : normalized;
  return safe.length <= 120 ? safe : safe.substring(0, 120);
}

String _boundedOutcomeLabel(String value) {
  final normalized = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  final trimmed = normalized.isEmpty ? 'Unit' : normalized;
  return trimmed.length <= 80 ? trimmed : trimmed.substring(0, 80);
}

String _normalizedOutcomeLabelKey(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
