import 'package:catch_dating_app/onboarding/presentation/onboarding_screen.dart';
import 'package:catch_dating_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_controller.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('welcome keeps the step-flow scaffold; setup owns its screen', (
    tester,
  ) async {
    final container = createOnboardingTestContainer();
    addTearDown(container.dispose);

    await pumpOnboardingScreen(
      tester,
      container: container,
      child: const OnboardingScreen(),
    );
    expect(find.byType(CatchScaffold), findsOneWidget);
    expect(find.byType(SetupStepScreen), findsNothing);

    container
        .read(onboardingControllerProvider.notifier)
        .goToStep(OnboardingStep.you);
    await pumpOnboardingUi(tester);

    expect(find.byType(SetupStepScreen), findsOneWidget);
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.text('What should people call you?'), findsOneWidget);
  });
}
