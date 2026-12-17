import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_controller.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('welcome is full bleed; every other step owns its setup screen', (
    tester,
  ) async {
    // Photos and prompts read the guest's profile; a signed-out guest has none.
    final container = createOnboardingTestContainer(
      overrides: [
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);

    await pumpOnboardingScreen(
      tester,
      container: container,
      child: const OnboardingScreen(),
    );
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(SetupStepScreen), findsNothing);

    container
        .read(onboardingControllerProvider.notifier)
        .goToStep(OnboardingStep.you);
    await pumpOnboardingUi(tester);

    expect(find.byType(SetupStepScreen), findsOneWidget);
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.text('What should people call you?'), findsOneWidget);

    for (final step in [OnboardingStep.photos, OnboardingStep.prompts]) {
      container.read(onboardingControllerProvider.notifier).goToStep(step);
      await pumpOnboardingUi(tester);

      expect(find.byType(SetupStepScreen), findsOneWidget, reason: step.name);
      expect(find.byType(CatchScreen), findsOneWidget, reason: step.name);
    }
  });
}
