import 'package:catch_formats/formats.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EventSuccessHostDraft draft({
    EventSuccessUnitKind unitKind = EventSuccessUnitKind.teams,
    int unitSize = 4,
    int? rounds,
  }) {
    final base = EventSuccessHostDraft.fromFormat(
      EventFormatSnapshot.fromActivityKind(ActivityKind.openActivity),
      targetAttendeeCount: 20,
    );
    return base
        .copyWith(selectedModuleIds: {EventSuccessModuleCatalog.microPods.id})
        .copyWith(
          signUpTogether: true,
          structureConfig: base.structureConfig.copyWith(
            unitKind: unitKind,
            unitSize: unitSize,
            rotationIntervalMinutes: rounds,
          ),
        );
  }

  test('a pair or team always fills exactly one group', () {
    expect(draft().entry, EventEntrySettings.together(4));
    expect(draft().entry.kind, EventEntryKind.team);
    expect(draft(unitSize: 6).entry.maxMembers, 6);
    expect(draft(unitSize: 2).entry.kind, EventEntryKind.pair);
  });

  test('everyone comes alone when groups change every round or there are '
      'none, and the choice comes back with the groups', () {
    const alone = EventEntrySettings.person();
    final rounds = draft(rounds: 15);
    expect(rounds.entry, alone);
    expect(draft(unitKind: EventSuccessUnitKind.wholeGroup).entry, alone);
    expect(
      rounds
          .copyWith(
            structureConfig: rounds.structureConfig.copyWith(
              rotationIntervalMinutes: null,
            ),
          )
          .entry,
      EventEntrySettings.together(4),
    );
  });

  test('saved settings survive a round trip, and an unknown kind is alone', () {
    final team = EventEntrySettings.together(4);
    expect(
      EventEntrySettings.fromJson(Map<String, dynamic>.of(team.toJson())),
      team,
    );
    expect(
      EventEntrySettings.fromJson(const {'kind': 'crowd'}),
      const EventEntrySettings.person(),
    );
  });
}
