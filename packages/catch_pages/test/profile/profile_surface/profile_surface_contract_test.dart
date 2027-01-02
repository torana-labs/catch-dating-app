import 'package:catch_pages/profile/profile_surface/profile_body.dart';
import 'package:catch_pages/profile/profile_surface/profile_view.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the photo fills its card and the name stands under it', (
    tester,
  ) async {
    await _setProfileViewport(tester);
    await tester.pumpWidget(
      _profileHarness(
        const ProfileView(
          name: 'Maya',
          age: 29,
          kicker: 'Was at · Sundowner 5K',
          metaLine: 'Designer · Bandra',
          sections: [ProfilePhotoSectionData(imageUrl: '')],
        ),
      ),
    );

    // Words are written as they are, never in capitals.
    expect(find.text('Was at · Sundowner 5K'), findsOneWidget);
    expect(find.text('Designer · Bandra'), findsOneWidget);
    final photos = find.byType(ProfilePhotoCard);
    expect(photos, findsNWidgets(2), reason: 'further photos look the same');
    final first = tester.getRect(photos.at(0));
    expect(tester.getRect(photos.at(1)).width, first.width);
    expect(
      tester.getTopLeft(find.text('Maya, 29')).dy,
      greaterThan(first.bottom),
    );
    // With no photo the box still shows against the white page.
    final tokens = CatchTokens.of(tester.element(photos.at(0)));
    final empty = tester.widget<CatchImageFallbackSurface>(
      find.descendant(
        of: find.byType(ProfileHeader),
        matching: find.byType(CatchImageFallbackSurface),
      ),
    );
    expect(empty.backgroundColor, tokens.tile);
    expect(empty.backgroundColor, isNot(tokens.ground));
  });

  testWidgets('profile body uses DS hint rows and one line of signals', (
    tester,
  ) async {
    await _setProfileViewport(tester);
    await tester.pumpWidget(
      _profileHarness(
        const ProfileView(
          name: 'Maya',
          age: 29,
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
    expect(find.text('PACE'), findsNothing);
    expect(
      find.text('Shared run context from the same event.'),
      findsOneWidget,
    );
    expect(find.text('Both profiles mention dawn miles.'), findsOneWidget);
    expect(find.text('Verified photos · Active this week'), findsOneWidget);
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
