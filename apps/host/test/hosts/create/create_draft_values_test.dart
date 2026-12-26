import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a locked format keeps back only the format', () {
    final patch = createBasicsPatch(
      EventDraft(
        id: 'draft-1',
        organizerId: 'organizer-1',
        savedAt: DateTime(2026, 11, 27),
        description: 'Easy miles, then coffee.',
        distance: '7.5',
        paceName: 'moderate',
        durationMinutes: 90,
        meetingPoint: 'Sample Park',
        startingPointLat: 22.7,
        startingPointLng: 75.8,
      ),
      CreateFormat.run,
      includeWhere: true,
    );

    expect(patch.eventFormat, isNotNull);
    expect(
      createPatchWithoutFormat(patch).toJson(),
      Map<String, Object?>.of(patch.toJson())..remove('eventFormat'),
    );
  });
}
