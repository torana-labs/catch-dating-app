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

String eventSuccessRevealCompatibilityLabel(String value) => switch (value) {
  'mutual_interest' => 'Mutual interest',
  'questionnaire_match' => 'Shared clue',
  'balanced' => 'Balanced',
  'social' => 'Social fit',
  'mixed' => 'Mixed group',
  _ => 'Host fit',
};

String eventSuccessRevealCompatibilityExplanation(String value) =>
    switch (value) {
      'mutual_interest' => 'You both showed stronger interest for this round.',
      'questionnaire_match' =>
        'You share an event answer that can make this round easier to start.',
      'balanced' => 'Balanced by the host for variety and comfort.',
      'social' => 'A lightweight social pairing for this format.',
      'mixed' =>
        'A group fit balanced across shared interests and social signals.',
      _ => 'Adjusted by the host for the live room.',
    };

bool eventSuccessRevealIsStrongCompatibilitySignal(String value) =>
    value == 'mutual_interest' || value == 'questionnaire_match';

String eventSuccessRevealSkipLabel(EventSuccessRevealAssignmentKind kind) =>
    kind == EventSuccessRevealAssignmentKind.rotations
    ? 'Skip rotations'
    : 'Skip micro-pods';

String eventSuccessRevealJoinLabel(EventSuccessRevealAssignmentKind kind) =>
    kind == EventSuccessRevealAssignmentKind.rotations
    ? 'Join rotations'
    : 'Join micro-pods';

extension EventSuccessRevealCapitalization on String {
  String get capitalized {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
