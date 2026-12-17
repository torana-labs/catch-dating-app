import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/phone_preview.dart';
import 'fixtures.dart';
import 'scope.dart';
import 'setup.dart';

final _profileReadyPhotos = ProfileSurfaceFixtures.viewer.copyWith(
  profileComplete: false,
  profilePhotos: ProfileSurfaceFixtures.viewer.profilePhotos
      .take(2)
      .toList(growable: false),
);

@widgetbook.UseCase(
  name: 'Photo grid states',
  type: OnboardingPhotosBody,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget photosPageStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'OnboardingPhotosBody',
    children: [
      WidgetbookPhoneStateCard(
        label: 'no photos disabled',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookOnboardingScope(
            profile: widgetbookOnboardingProfileNoPhotos,
            child: OnboardingPhotosBody(
              frame: widgetbookSetupFrame(context, OnboardingStep.photos),
            ),
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'one photo disabled',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookOnboardingScope(
            profile: widgetbookOnboardingProfileOnePhoto,
            child: OnboardingPhotosBody(
              frame: widgetbookSetupFrame(context, OnboardingStep.photos),
            ),
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'minimum photos',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookOnboardingScope(
            profile: _profileReadyPhotos,
            child: OnboardingPhotosBody(
              frame: widgetbookSetupFrame(context, OnboardingStep.photos),
            ),
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'profile completion copy',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookOnboardingScope(
            profile: _profileReadyPhotos,
            child: OnboardingPhotosBody(
              frame: widgetbookSetupFrame(
                context,
                OnboardingStep.photos,
                entryMode: OnboardingEntryMode.profileCompletion,
              ),
              profileCompletionOnly: true,
            ),
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'upload pending',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookOnboardingScope(
            profile: widgetbookOnboardingProfileOnePhoto,
            uploadState: widgetbookOnboardingSecondPhotoUploadingState,
            child: OnboardingPhotosBody(
              frame: widgetbookSetupFrame(
                context,
                OnboardingStep.photos,
                entryMode: OnboardingEntryMode.profileCompletion,
              ),
              profileCompletionOnly: true,
            ),
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'text scale 2',
        child: WidgetbookMaterialPhoneFrame(
          child: WidgetbookPhoneMediaOverride(
            textScale: 2,
            child: WidgetbookOnboardingScope(
              profile: widgetbookOnboardingProfileOnePhoto,
              child: OnboardingPhotosBody(
                frame: widgetbookSetupFrame(
                  context,
                  OnboardingStep.photos,
                  entryMode: OnboardingEntryMode.profileCompletion,
                ),
                profileCompletionOnly: true,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
