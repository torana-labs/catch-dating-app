import 'package:catch_l10n/l10n.dart';

/// Where someone is in the app's first run.
///
/// Setup is four steps after sign-in: [you] (name and birthday), [about]
/// (gender, who they'd like to meet, one prompt and Instagram), [likes] (the
/// formats they'd go to) and [city]. The profile document is written once, at
/// the end of [city].
///
/// [photos], [prompts] and [runningPrefs] are not part of setup. They are
/// completion gates other surfaces open through an onboarding intent: the
/// social profile an after-event pick needs, and the run preferences some run
/// events ask for before booking.
enum OnboardingStep {
  welcome,
  you,
  about,
  likes,
  city,
  photos,
  prompts,
  runningPrefs;

  static OnboardingStep? fromIndex(int index) {
    if (index < 0 || index >= OnboardingStep.values.length) return null;
    return OnboardingStep.values[index];
  }

  /// The four steps of setup, in order.
  static const setupSteps = [you, about, likes, city];
}

extension OnboardingStepX on OnboardingStep {
  bool get showsProgress => this != OnboardingStep.welcome;

  /// Whether this step is one of the four setup screens, which own their frame.
  bool get isSetupStep => OnboardingStep.setupSteps.contains(this);

  /// One-based position in setup, or null outside it.
  int? get setupPosition {
    final index = OnboardingStep.setupSteps.indexOf(this);
    return index < 0 ? null : index + 1;
  }

  /// The step's title, and the line under it where the step has one.
  ///
  /// Setup steps ask the same question in every entry mode, except that a
  /// completion visit to [OnboardingStep.you] asks only for the birthday. The
  /// completion gates keep their conditional copy.
  ({String title, String? subtitle}) headerCopy({
    required AppLocalizations l10n,
    required bool profileCompletionOnly,
    required bool runPreferencesOnly,
  }) {
    return switch (this) {
      OnboardingStep.welcome => (
        title: l10n.onboardingOnboardingStepTitleWelcome,
        subtitle: null,
      ),
      OnboardingStep.you => (
        title: profileCompletionOnly
            ? l10n.onboardingSetupYouTitleBirthday
            : l10n.onboardingSetupYouTitle,
        subtitle: null,
      ),
      OnboardingStep.about => (
        title: l10n.onboardingSetupAboutTitle,
        subtitle: null,
      ),
      OnboardingStep.likes => (
        title: l10n.onboardingSetupLikesTitle,
        subtitle: l10n.onboardingSetupLikesSubtitle,
      ),
      OnboardingStep.city => (
        title: l10n.onboardingSetupCityTitle,
        subtitle: null,
      ),
      OnboardingStep.photos =>
        profileCompletionOnly
            ? (
                title: l10n.onboardingOnboardingStepTitleCompleteYourProfileFor,
                subtitle:
                    l10n.onboardingOnboardingStepSubtitleCatchesNeedPhotosSo,
              )
            : (
                title: l10n.onboardingOnboardingStepTitleShowYourself,
                subtitle: l10n.onboardingOnboardingStepSubtitleAddAtLeast2,
              ),
      OnboardingStep.prompts =>
        profileCompletionOnly
            ? (
                title: l10n.onboardingOnboardingStepTitleAddPromptsToStart,
                subtitle: l10n
                    .onboardingOnboardingStepSubtitlePromptsGivePeopleSomething,
              )
            : (
                title: l10n.onboardingOnboardingStepTitleShowYourPersonality,
                subtitle: l10n.onboardingOnboardingStepSubtitleAnswer3PromptsTo,
              ),
      OnboardingStep.runningPrefs =>
        profileCompletionOnly
            ? (
                title:
                    l10n.onboardingOnboardingStepTitleFinishYourCatchesProfile,
                subtitle:
                    l10n.onboardingOnboardingStepSubtitleTheseAreOptionalBut,
              )
            : runPreferencesOnly
            ? (
                title: l10n.onboardingOnboardingStepTitleSetYourRunPreferences,
                subtitle: l10n.onboardingOnboardingStepSubtitleWeOnlyAskFor,
              )
            : (
                title: l10n.onboardingOnboardingStepTitleYourRunningStyle,
                subtitle:
                    l10n.onboardingOnboardingStepSubtitleHelpUsFindCompatible,
              ),
    };
  }

  OnboardingStep get minimumBackStep {
    if (index >= OnboardingStep.you.index) {
      return OnboardingStep.you;
    }
    return OnboardingStep.welcome;
  }

  OnboardingStep? previousWithin(OnboardingStep minimumStep) {
    if (index <= minimumStep.index) {
      return null;
    }
    return OnboardingStep.values[index - 1];
  }
}
