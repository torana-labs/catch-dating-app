import 'package:catch_host_app/organizer/live_guide_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  testWidgets('a manager reads whether the guide is on', (tester) async {
    await pumpOrganizerBody(
      tester,
      OrganizerLiveGuideBody(
        defaults: lanternLane().hostDefaults,
        editable: false,
        onChanged: (_) => fail('a manager cannot change the guide'),
      ),
    );

    expect(find.byKey(const ValueKey('live-guide-read')), findsOneWidget);
    expect(find.text('Use your own plan'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
  });

  testWidgets('the owner turns the guide on, and a failed save says why', (
    tester,
  ) async {
    final updates = <Object>[];
    await pumpOrganizerBody(
      tester,
      OrganizerLiveGuideBody(
        defaults: lanternLane().hostDefaults,
        editable: true,
        errorMessage: 'Could not save.',
        onChanged: updates.add,
      ),
    );

    expect(find.byKey(const ValueKey('live-guide-read')), findsNothing);
    expect(find.text('Could not save.'), findsOneWidget);
    final guideToggle = find.descendant(
      of: find.widgetWithText(CatchSettingRow, 'Use your own plan'),
      matching: find.byType(CatchToggleInput),
    );
    await tester.tap(guideToggle);
    expect(updates, hasLength(1));
  });
}
