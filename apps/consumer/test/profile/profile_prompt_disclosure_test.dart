import 'package:catch_consumer_app/profile/profile_editor.dart';
import 'package:catch_consumer_app/profile/widgets/profile_prompt_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/domain/photo_upload_state.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the prompts that are there show, and one more can be added', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 2200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (
      var completedCount = 0;
      completedCount <= maxProfilePromptAnswers;
      completedCount++
    ) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: CatchPane(
                key: const ValueKey('profile-tab-scroll-view'),
                child: ProfileEditor(
                  data: CatchData.ready(
                    _profileWithCompletedPrompts(completedCount),
                  ),
                  uploadState: const PhotoUploadState(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // An empty profile opens its first prompt; the next ones are added.
      expect(
        find.byType(ProfilePromptSection),
        findsNWidgets(completedCount == 0 ? 1 : completedCount),
      );
      expect(
        find.text('Add a prompt'),
        completedCount == 0 || completedCount == maxProfilePromptAnswers
            ? findsNothing
            : findsOneWidget,
      );
    }
  });
}

UserProfile _profileWithCompletedPrompts(int completedCount) {
  return UserProfile(
    uid: 'profile-prompt-disclosure-user',
    name: 'Profile Tester',
    firstName: 'Profile',
    lastName: 'Tester',
    dateOfBirth: DateTime(1995, 6, 15),
    gender: Gender.man,
    phoneNumber: '+910000000000',
    profileComplete: true,
    interestedInGenders: const [Gender.woman],
    profilePrompts: [
      for (final promptId in defaultProfilePromptIds.take(completedCount))
        profilePromptAnswerFor(
          definition: profilePromptDefinition(promptId),
          answer: 'Answer for $promptId',
        ),
    ],
  );
}
