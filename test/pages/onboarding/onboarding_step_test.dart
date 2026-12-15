import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l10n = AppLocalizationsEn();

  group('OnboardingStepX', () {
    test('setup is four steps, in order', () {
      expect(OnboardingStep.setupSteps, [
        OnboardingStep.you,
        OnboardingStep.about,
        OnboardingStep.likes,
        OnboardingStep.city,
      ]);
      expect(OnboardingStep.you.setupPosition, 1);
      expect(OnboardingStep.city.setupPosition, 4);
      expect(OnboardingStep.photos.setupPosition, isNull);
      expect(OnboardingStep.photos.isSetupStep, isFalse);
    });

    test('shows progress for every step after welcome', () {
      expect(OnboardingStep.welcome.showsProgress, isFalse);
      expect(OnboardingStep.you.showsProgress, isTrue);
      expect(OnboardingStep.runningPrefs.showsProgress, isTrue);
    });

    test('locks back navigation to the first setup step', () {
      expect(OnboardingStep.welcome.minimumBackStep, OnboardingStep.welcome);
      expect(OnboardingStep.you.minimumBackStep, OnboardingStep.you);
      expect(OnboardingStep.city.minimumBackStep, OnboardingStep.you);
    });

    test('returns the previous step only when still above the minimum', () {
      expect(
        OnboardingStep.about.previousWithin(OnboardingStep.welcome),
        OnboardingStep.you,
      );
      expect(OnboardingStep.you.previousWithin(OnboardingStep.you), isNull);
      expect(
        OnboardingStep.city.previousWithin(OnboardingStep.you),
        OnboardingStep.likes,
      );
    });
  });

  group('OnboardingStepX.headerCopy', () {
    ({String title, String? subtitle}) copy(
      OnboardingStep step, {
      bool profileCompletionOnly = false,
      bool runPreferencesOnly = false,
    }) => step.headerCopy(
      l10n: l10n,
      profileCompletionOnly: profileCompletionOnly,
      runPreferencesOnly: runPreferencesOnly,
    );

    test('asks one question per setup step', () {
      expect(copy(OnboardingStep.you).title, 'What should people call you?');
      expect(
        copy(OnboardingStep.you, profileCompletionOnly: true).title,
        "When's your birthday?",
      );
      expect(copy(OnboardingStep.about).title, 'A bit about you');
      expect(copy(OnboardingStep.likes).title, 'What would you go to?');
      expect(copy(OnboardingStep.likes).subtitle, isNotNull);
      expect(copy(OnboardingStep.city).title, 'Where are you?');
    });

    test('photos/prompts switch copy in profile-completion mode', () {
      expect(copy(OnboardingStep.photos).title, 'Show yourself');
      expect(
        copy(OnboardingStep.photos, profileCompletionOnly: true).title,
        'Complete your profile to stay in touch',
      );
      expect(copy(OnboardingStep.prompts).title, 'Show your personality');
      expect(
        copy(OnboardingStep.prompts, profileCompletionOnly: true).title,
        'Add prompts so people know you',
      );
    });

    test('running prefs distinguishes completion vs run-only entry', () {
      expect(copy(OnboardingStep.runningPrefs).title, 'Your running style');
      expect(
        copy(OnboardingStep.runningPrefs, profileCompletionOnly: true).title,
        'Finish your profile',
      );
      expect(
        copy(OnboardingStep.runningPrefs, runPreferencesOnly: true).title,
        'Set your run preferences',
      );
    });
  });
}
