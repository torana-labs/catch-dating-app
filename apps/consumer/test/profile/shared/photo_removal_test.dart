import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid_keys.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A photo tile carries no delete button, so removing a photo goes through the
/// opened photo, wherever the grid stands.
void main() {
  final pages = <String, Widget>{
    'profile editing': const ProfileEditScreen(),
    'the photos step': const OnboardingPhotosBody(
      frame: SetupStepFrame(
        topBar: OnboardingTopBarState(
          step: OnboardingStep.photos,
          title: 'Photos',
          subtitle: null,
          stepNumber: 1,
          stepTotal: 4,
          canGoBack: false,
        ),
        onBack: null,
      ),
    ),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('a photo is removed through the opened photo from $name', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final profile = ProfileSurfaceFixtures.viewer;
      final before = profile.effectiveProfilePhotos;
      final repository = _PhotoRepository(profile);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(AsyncData<String?>(profile.uid)),
            watchUserProfileProvider.overrideWith(
              (ref) => Stream.value(profile),
            ),
            userProfileRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(theme: AppTheme.light, home: page),
        ),
      );
      await pumpFeatureUi(tester);

      await tester.tap(find.byKey(PhotoGridKeys.slot(1)));
      await pumpFeatureUi(tester);
      final delete = find.text('Delete photo');
      await tester.ensureVisible(delete);
      await tester.pump();
      await tester.tap(delete);
      await pumpFeatureUi(tester);
      expect(repository.saved, isNull, reason: 'it asks first');

      await tester.tap(find.widgetWithText(CatchButton, 'Delete'));
      await pumpFeatureUi(tester);

      expect(repository.saved, hasLength(before.length - 1));
      expect(
        repository.saved!.map((photo) => photo.storagePath),
        isNot(contains(before[1].storagePath)),
      );
      expect(find.text('Delete photo'), findsNothing);
    });
  }
}

class _PhotoRepository extends Fake implements UserProfileRepository {
  _PhotoRepository(this.profile);

  final UserProfile profile;
  List<ProfilePhoto>? saved;

  @override
  Future<UserProfile?> fetchUserProfile({required String? uid}) async =>
      profile;

  @override
  Future<void> updateProfilePhotos({
    required String uid,
    required List<ProfilePhoto> profilePhotos,
  }) async => saved = profilePhotos;
}
