import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Nothing but staying in touch needs photos, so "Later" lets a person go on
/// with what they were doing, and never back to a page that returns here.
void main() {
  for (final (from, expected) in [
    ('/events/event-1/recap', '/events/event-1/recap'),
    (Routes.filtersScreen.path, Routes.dashboardScreen.path),
    (null, Routes.dashboardScreen.path),
  ]) {
    testWidgets('Later from ${from ?? 'nowhere'} opens $expected', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: profileCompletionLocation(from: from),
        errorBuilder: (_, _) => const SizedBox.shrink(),
        routes: [
          GoRoute(
            path: Routes.onboardingScreen.path,
            builder: (_, _) => const OnboardingPhotosBody(
              frame: SetupStepFrame(
                topBar: OnboardingTopBarState(
                  title: 'Photos',
                  subtitle: null,
                  stepNumber: 3,
                  stepTotal: 4,
                  canGoBack: false,
                ),
                onBack: null,
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            watchUserProfileProvider.overrideWith(
              (ref) =>
                  Stream.value(buildUser().copyWith(profilePhotos: const [])),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await pumpFeatureUi(tester);

      await tester.tap(find.text('Later'));
      await pumpFeatureUi(tester);

      expect(router.routerDelegate.currentConfiguration.uri.path, expected);
    });
  }

  testWidgets('a visit from an event can be left from its first step', (
    tester,
  ) async {
    const from = '/events/event-1';
    final container = createOnboardingTestContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: profileCompletionLocation(
        from: from,
        eventRequirements: const ['genderRequired'],
      ),
      errorBuilder: (_, _) => const SizedBox.shrink(),
      routes: [
        GoRoute(
          path: Routes.onboardingScreen.path,
          builder: (_, _) => const OnboardingScreen(
            profileCompletionOnly: true,
            eventRequirements: ['genderRequired'],
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await pumpFeatureUi(tester);
    container
        .read(onboardingControllerProvider.notifier)
        .goToStep(OnboardingStep.about);
    await pumpFeatureUi(tester);

    await tester.tap(findByTooltip('Back'));
    await pumpFeatureUi(tester);
    expect(router.routerDelegate.currentConfiguration.uri.path, from);
  });
}
