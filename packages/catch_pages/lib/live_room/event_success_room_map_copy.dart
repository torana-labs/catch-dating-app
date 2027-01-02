import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:flutter/widgets.dart';

/// How many occupants a unit tile names before it counts the rest.
const _namedOccupants = 2;

/// The unit's occupants compactly, "Rhea, Dev +2": first names from their
/// public profiles, or the assignment's own title when no profile is loaded.
/// Null for an empty unit.
String? roomMapOccupantSummary(
  BuildContext context,
  List<EventSuccessAssignment> assignments,
  Map<String, PublicProfile> profileByUid,
) {
  if (assignments.isEmpty) return null;
  final ordered = [...assignments]
    ..sort((left, right) => left.uid.compareTo(right.uid));
  final names = [
    for (final assignment in ordered)
      _firstName(profileByUid[assignment.uid]?.name) ?? assignment.displayTitle,
  ];
  final named = names.take(_namedOccupants).join(', ');
  final more = names.length - _namedOccupants;
  return more > 0
      ? context.l10n.eventSuccessRoomMapUnitOccupantsMore(
          names: named,
          count: more,
        )
      : named;
}

String? _firstName(String? name) {
  final first = name?.trim().split(RegExp(r'\s+')).first;
  return first == null || first.isEmpty ? null : first;
}

/// How full the unit is, "3 of 4", and how many of its attendees the Host
/// has confirmed are there: the seat rings used to show that per seat.
String roomMapOccupancyLabel(
  BuildContext context,
  EventSuccessLayoutUnit unit,
  List<EventSuccessAssignment> assignments,
) {
  final confirmed = assignments
      .where((assignment) => assignment.confirmedLayoutUnitId == unit.id)
      .length;
  return confirmed == 0
      ? context.l10n.eventSuccessRoomMapUnitOccupancy(
          occupied: assignments.length,
          capacity: unit.capacity,
        )
      : context.l10n.eventSuccessRoomMapUnitOccupancyConfirmed(
          occupied: assignments.length,
          capacity: unit.capacity,
          confirmed: confirmed,
        );
}

String roomMapReasonLabel(
  BuildContext context,
  EventSuccessSpatialDestinationReason reason,
) => switch (reason) {
  EventSuccessSpatialDestinationReason.capacity =>
    context.l10n.eventSuccessRoomMapReasonCapacity,
  EventSuccessSpatialDestinationReason.safetyKeepApart =>
    context.l10n.eventSuccessRoomMapReasonSafety,
  EventSuccessSpatialDestinationReason.declaredConstraint =>
    context.l10n.eventSuccessRoomMapReasonConstraint,
};
