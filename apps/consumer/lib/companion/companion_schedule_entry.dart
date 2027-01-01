import 'package:catch_live/domain/event_success_assignment.dart';

/// One entry of a guest's rotation schedule, in round order: a game, or a
/// round sitting out on the bench.
sealed class RotationScheduleEntry {
  const RotationScheduleEntry(this.roundIndex);

  final int roundIndex;
}

final class RotationScheduleSlot extends RotationScheduleEntry {
  RotationScheduleSlot(this.slot) : super(slot.roundIndex);

  final EventSuccessRotationSlot slot;
}

final class RotationScheduleBench extends RotationScheduleEntry {
  RotationScheduleBench(this.slot) : super(slot.roundIndex);

  final EventSuccessSitOutSlot slot;
}

/// The schedule in round order. Bench rounds are listed only when the
/// server says where to go (doubles: the common area), so one-on-one and pair
/// rotations look as before.
List<RotationScheduleEntry> rotationScheduleEntries(
  EventSuccessAssignment assignment,
) {
  final entries = <RotationScheduleEntry>[
    for (final slot in assignment.rotationSlots) RotationScheduleSlot(slot),
    for (final slot in assignment.sitOutSlots)
      if (slot.benchNote != null) RotationScheduleBench(slot),
  ]..sort((a, b) => a.roundIndex.compareTo(b.roundIndex));
  return entries;
}
