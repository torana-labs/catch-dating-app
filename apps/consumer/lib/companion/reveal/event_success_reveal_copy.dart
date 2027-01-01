import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';

int eventSuccessRevealRemainingSeconds(EventSuccessPlan plan, DateTime now) =>
    (plan.revealRemaining(now).inMilliseconds / 1000)
        .ceil()
        .clamp(0, 60)
        .toInt();

int eventSuccessRevealSafeRoundIndex(int value, int roundCount) {
  if (roundCount <= 0) return 0;
  return value.clamp(0, roundCount - 1).toInt();
}

EventSuccessRotationSlot? eventSuccessRevealSlotForRound(
  EventSuccessAssignment assignment,
  int roundIndex,
) {
  for (final slot in assignment.rotationSlots) {
    if (slot.roundIndex == roundIndex) return slot;
  }
  return null;
}

EventSuccessGroupRotationSlot? eventSuccessRevealGroupSlotForRound(
  EventSuccessAssignment assignment,
  int roundIndex,
) {
  for (final slot in assignment.groupRotationSlots) {
    if (slot.roundIndex == roundIndex) return slot;
  }
  return null;
}

String eventSuccessRevealCompatibilityExplanation(String value) =>
    switch (value) {
      'mutual_interest' => 'A good match for both of you.',
      'questionnaire_match' =>
        'You gave a similar answer to one of the questions.',
      'balanced' => 'Picked to give everyone a good mix.',
      'social' => 'Someone to spend this round with.',
      'mixed' =>
        'A group with a few things in common.',
      _ => 'Picked by the host.',
    };

bool eventSuccessRevealIsStrongCompatibilitySignal(String value) =>
    value == 'mutual_interest' || value == 'questionnaire_match';

String eventSuccessRevealSkipLabel(EventSuccessRevealAssignmentKind kind) =>
    kind == EventSuccessRevealAssignmentKind.rotations
    ? 'Don’t pair me up'
    : 'Leave me out of groups';

String eventSuccessRevealJoinLabel(EventSuccessRevealAssignmentKind kind) =>
    kind == EventSuccessRevealAssignmentKind.rotations
    ? 'Pair me up with people'
    : 'Put me in a group';
