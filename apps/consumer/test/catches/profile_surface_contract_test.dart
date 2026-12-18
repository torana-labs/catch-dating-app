import 'package:catch_consumer_app/catches/shared/profile_surface/profile_body.dart';
import 'package:catch_consumer_app/catches/shared/profile_surface/profile_view.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('hero formats profile identity in the person-polaroid material', (
    tester,
  ) async {
    await _setProfileViewport(tester);
    await tester.pumpWidget(
      _profileHarness(
        const ProfileView(
          name: 'Maya',
          age: 29,
          kicker: 'was at · sundowner 5k',
          metaLine: 'designer · bandra',
        ),
      ),
    );

    expect(find.text('Maya, 29'), findsOneWidget);
    expect(find.text('DESIGNER · BANDRA'), findsOneWidget);

    final kicker = tester.widget<Text>(find.text('WAS AT · SUNDOWNER 5K'));
    expect(kicker.style?.color, CatchTokens.editorialLight.primary);
    expect(find.byKey(const ValueKey('person-polaroid')), findsOneWidget);
  });

  testWidgets('profile body uses DS hint rows and chips', (tester) async {
    await _setProfileViewport(tester);
    await tester.pumpWidget(
      _profileHarness(
        const ProfileView(
          name: 'Maya',
          age: 29,
          kickerActivity: ActivityKind.socialRun,
          sections: [
            ProfileCompatibilitySectionData(
              title: 'Why you might click',
              reasons: [
                'Shared run context from the same event.',
                'Both profiles mention dawn miles.',
              ],
              confidence: ['Verified photos', 'Active this week'],
            ),
          ],
        ),
      ),
    );

    // Running preferences are not part of the profile: no pace or distance.
    expect(find.byType(CatchMetricSection), findsNothing);
    expect(find.text('PACE'), findsNothing);
    expect(
      find.text('Shared run context from the same event.'),
      findsOneWidget,
    );
    expect(find.text('Both profiles mention dawn miles.'), findsOneWidget);
    expect(find.byType(CatchChip), findsNWidgets(2));
    expect(find.byType(CatchBadge), findsNothing);
  });
}

Widget _profileHarness(ProfileView view) {
  return MaterialApp(
    theme: AppTheme.light,
    home: ProfileBody(data: view),
  );
}

Future<void> _setProfileViewport(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(440, 1600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
