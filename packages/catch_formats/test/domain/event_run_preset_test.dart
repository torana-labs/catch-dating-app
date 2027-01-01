import 'package:catch_formats/formats.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:flutter_test/flutter_test.dart';

/// The values a host can start from: the shared catalog's, on any format.
void main() {
  EventSuccessHostDraft draftOf(ActivityKind activity) =>
      EventSuccessHostDraft.fromFormat(
        EventFormatSnapshot.fromActivityKind(activity),
        targetAttendeeCount: 32,
      );
  EventRunPreset preset(String id) =>
      EventRunPreset.all.singleWhere((preset) => preset.id == id);

  test('a tournament is even pairs in pools, then a knockout', () {
    final draft = preset('tournament').fill(draftOf(ActivityKind.pickleball));
    expect(draft.entry, EventEntrySettings.together(2));
    expect(draft.progression?.kind, EventProgressionKind.poolsThenKnockout);
    expect(draft.result?.kind, EventResultKind.match);
    expect(draft.structureConfig.rotates, isFalse);
    expect(draft.structureConfig.balanceActivityAttributes, [
      EventSuccessActivityAssignmentAttribute.skillBand,
    ]);
    // Somewhere to play, for an activity that has no courts of its own too.
    final open = preset('tournament').fill(draftOf(ActivityKind.openActivity));
    expect(open.structureConfig.resourceCapacity?.concurrentUnits, 1);
  });

  test('a hackathon is teams with a turn each and judges', () {
    final draft = preset('hackathon').fill(draftOf(ActivityKind.openActivity));
    expect(draft.entry, EventEntrySettings.together(4));
    expect(draft.progression?.kind, EventProgressionKind.turns);
    expect(draft.result?.kind, EventResultKind.judged);
    expect(draft.structureConfig.balanceActivityAttributes, isEmpty);
  });

  test('one can follow the other, and leaves nothing of it behind', () {
    final start = draftOf(ActivityKind.openActivity);
    final hackathon = preset('hackathon');
    final after = hackathon.fill(preset('tournament').fill(start));
    expect(after.entry, hackathon.fill(start).entry);
    expect(after.progression?.kind, EventProgressionKind.turns);
    expect(after.structureConfig.balanceActivityAttributes, isEmpty);
    expect(after.isModuleSelected('guided_rotations'), isFalse);
  });
}
