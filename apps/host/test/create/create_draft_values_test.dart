import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a locked format keeps back only the format', () {
    final patch = createBasicsPatch(
      EventDraft(
        id: 'draft-1',
        organizerId: 'organizer-1',
        savedAt: DateTime(2026, 11, 27),
        activityKind: ActivityKind.socialRun.name,
        description: 'Easy miles, then coffee.',
        distance: '7.5',
        paceName: 'moderate',
        durationMinutes: 90,
        meetingPoint: 'Sample Park',
        startingPointLat: 22.7,
        startingPointLng: 75.8,
      ),
      includeWhere: true,
    );

    expect(patch.eventFormat, isNotNull);
    expect(
      createPatchWithoutFormat(patch).toJson(),
      Map<String, Object?>.of(patch.toJson())..remove('eventFormat'),
    );
  });

  group('an event keeps its own activity', () {
    EventDraft draft({
      required ActivityKind activity,
      EventInteractionModel? model,
      String? label,
      Map<String, dynamic>? routePlan,
    }) => EventDraft(
      id: 'draft-1',
      organizerId: 'organizer-1',
      savedAt: DateTime(2026, 11, 27),
      activityKind: activity.name,
      interactionModel: (model ?? activity.defaultInteractionModel).name,
      customActivityLabel: label,
      routePlan: routePlan,
    );

    test('every activity is saved as itself, not as one of the six', () {
      for (final activity in ActivityKind.values) {
        expect(
          createBasicsPatch(draft(activity: activity)).eventFormat?.value,
          EventFormatSnapshot.fromActivityKind(activity),
          reason: activity.name,
        );
      }
    });

    test('a custom event keeps its name, structure and route', () {
      final format = createFormatOf(
        draft(
          activity: ActivityKind.openActivity,
          model: EventInteractionModel.teamRotations,
          label: ' Trivia night ',
          routePlan: const {'version': 1},
        ),
      )!;
      expect(format.customActivityLabel, 'Trivia night');
      expect(format.interactionModel, EventInteractionModel.teamRotations);
      expect(format.activityDetails['routePlan'], {'version': 1});
      expect(format.defaultPlaybookId, isNull);
    });

    test('a kind the host names keeps its results and its other settings', () {
      const saved = EventFormatSnapshot(
        activityKind: ActivityKind.openActivity,
        interactionModel: EventInteractionModel.teamRotations,
        customActivityLabel: 'Trivia night',
        eventSuccessPrimitives: {
          'durationShape': 'rounds',
          'unitOutcome': 'score',
        },
        activityDetails: {'formatSource': 'custom'},
      );
      final renamed = draft(
        activity: ActivityKind.openActivity,
        model: EventInteractionModel.teamRotations,
        label: 'Relay night',
      );
      final places = createFormatOf(
        renamed.copyWith(unitOutcome: 'rank'),
        saved: saved,
      )!;
      expect(places.customActivityLabel, 'Relay night');
      expect(places.eventSuccessPrimitives, {
        'durationShape': 'rounds',
        'unitOutcome': 'rank',
      });
      expect(places.activityDetails, {'formatSource': 'custom'});

      // Another way of running it starts from that way's own settings.
      final pairs = createFormatOf(
        renamed.copyWith(interactionModel: 'pairedRotations'),
        saved: saved,
      )!;
      expect(pairs.interactionModel, EventInteractionModel.pairedRotations);
      expect(pairs.eventSuccessPrimitives, isEmpty);
    });

    test('saving again keeps settings Create does not show', () {
      const saved = EventFormatSnapshot(
        activityKind: ActivityKind.tennis,
        interactionModel: EventInteractionModel.teamRotations,
        defaultPlaybookId: 'pub_quiz_team_mixer',
        eventSuccessPrimitives: {'durationShape': 'rounds'},
      );
      final same = draft(activity: ActivityKind.tennis);
      expect(createFormatOf(same, saved: saved), saved);
      expect(
        createFormatOf(draft(activity: ActivityKind.dinner), saved: saved),
        EventFormatSnapshot.fromActivityKind(ActivityKind.dinner),
      );
    });
  });
}
