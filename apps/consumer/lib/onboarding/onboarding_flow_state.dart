import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/profile_completion_reason.dart';

enum OnboardingEntryMode {
  standard,
  profileCompletion,
  eventBooking;

  static OnboardingEntryMode fromFlags({
    required bool profileCompletionOnly,
    List<String>? eventRequirements,
  }) {
    if (eventRequirements != null) return OnboardingEntryMode.eventBooking;
    if (profileCompletionOnly) return OnboardingEntryMode.profileCompletion;
    return OnboardingEntryMode.standard;
  }
}

class OnboardingFlowState {
  const OnboardingFlowState({
    required this.entryMode,
    required this.step,
    required this.previousStep,
    required this.topBar,
    required this.operationPending,
  });

  final OnboardingEntryMode entryMode;
  final OnboardingStep step;
  final OnboardingStep? previousStep;
  final OnboardingTopBarState? topBar;
  final bool operationPending;

  factory OnboardingFlowState.from({
    required AppLocalizations l10n,
    required OnboardingData data,
    required bool profileCompletionOnly,
    List<String>? eventRequirements,
    ProfileCompletionReason? completionReason,
  }) {
    final entryMode = OnboardingEntryMode.fromFlags(
      profileCompletionOnly: profileCompletionOnly,
      eventRequirements: eventRequirements,
    );
    final minimumStep = entryMode.minimumBackStepFor(data.step);
    final previousStep =
        eventRequirements != null &&
            !eventRequirements.contains('ageRestricted')
        ? null
        : data.step.previousWithin(minimumStep);

    return OnboardingFlowState(
      entryMode: entryMode,
      step: data.step,
      previousStep: previousStep,
      operationPending: data.operationPending,
      topBar: data.step.showsProgress
          ? OnboardingTopBarState.from(
              step: data.step,
              l10n: l10n,
              entryMode: entryMode,
              eventRequirements: eventRequirements,
              completionReason: completionReason,
              // A visit from elsewhere goes back there from its first step.
              canGoBack:
                  (previousStep != null || entryMode.profileCompletionOnly) &&
                  !data.operationPending,
            )
          : null,
    );
  }
}

extension OnboardingEntryModeX on OnboardingEntryMode {
  bool get profileCompletionOnly =>
      this == OnboardingEntryMode.profileCompletion ||
      this == OnboardingEntryMode.eventBooking;

  OnboardingStep minimumBackStepFor(OnboardingStep step) {
    if (this == OnboardingEntryMode.profileCompletion &&
        step.index >= OnboardingStep.photos.index) {
      return OnboardingStep.photos;
    }
    return step.minimumBackStep;
  }
}

class OnboardingTopBarState {
  const OnboardingTopBarState({
    required this.title,
    required this.subtitle,
    required this.stepNumber,
    required this.stepTotal,
    required this.canGoBack,
  });

  final String title;
  final String? subtitle;
  final int stepNumber;
  final int stepTotal;
  final bool canGoBack;

  factory OnboardingTopBarState.from({
    required AppLocalizations l10n,
    required OnboardingStep step,
    required OnboardingEntryMode entryMode,
    required bool canGoBack,
    List<String>? eventRequirements,
    ProfileCompletionReason? completionReason,
  }) {
    final profileCompletionOnly = entryMode.profileCompletionOnly;
    // Setup counts its three steps. A booking counts the questions its event
    // needs; the social profile counts birthday, about, photos and prompts.
    final progressIndex = eventRequirements != null
        ? (eventRequirements.contains('ageRestricted') &&
                  step == OnboardingStep.about
              ? 1
              : 0)
        : profileCompletionOnly
        ? switch (step) {
            OnboardingStep.about => 1,
            OnboardingStep.photos => 2,
            OnboardingStep.prompts => 3,
            _ => 0,
          }
        : (step.setupPosition ?? 1) - 1;
    final progressTotal = eventRequirements != null
        ? (eventRequirements.length > 1 ? 2 : 1)
        : profileCompletionOnly
        ? 4
        : OnboardingStep.setupSteps.length;
    final copy = step.headerCopy(
      l10n: l10n,
      profileCompletionOnly: profileCompletionOnly,
      completionReason: completionReason,
    );

    return OnboardingTopBarState(
      title: copy.title,
      subtitle: copy.subtitle,
      stepNumber: progressTotal == 1 ? 1 : progressIndex + 1,
      stepTotal: progressTotal,
      canGoBack: canGoBack,
    );
  }
}
