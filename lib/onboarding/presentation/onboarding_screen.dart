import 'dart:async';

import 'package:catch_dating_app/onboarding/presentation/onboarding_flow_state.dart';
import 'package:catch_dating_app/onboarding/presentation/pages/onboarding_photos_step.dart';
import 'package:catch_dating_app/onboarding/presentation/pages/onboarding_profile_prompts_step.dart';
import 'package:catch_dating_app/onboarding/presentation/pages/onboarding_running_prefs_step.dart';
import 'package:catch_dating_app/onboarding/presentation/setup/setup_about_step.dart';
import 'package:catch_dating_app/onboarding/presentation/setup/setup_city_step.dart';
import 'package:catch_dating_app/onboarding/presentation/setup/setup_likes_step.dart';
import 'package:catch_dating_app/onboarding/presentation/setup/setup_you_step.dart';
import 'package:catch_dating_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_controller.dart';
import 'package:catch_dating_app/pages/onboarding/onboarding_step.dart';
import 'package:catch_dating_app/pages/start/onboarding_welcome_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.profileCompletionOnly = false,
    this.runPreferencesOnly = false,
    this.eventRequirements,
  });

  final bool profileCompletionOnly;
  final bool runPreferencesOnly;
  final List<String>? eventRequirements;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        ref
            .read(onboardingControllerProvider.notifier)
            .initStep(
              profileCompletionOnly: widget.profileCompletionOnly,
              runPreferencesOnly: widget.runPreferencesOnly,
              eventRequirements: widget.eventRequirements,
            ),
      );
    });
  }

  @override
  void didUpdateWidget(covariant OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileCompletionOnly == widget.profileCompletionOnly &&
        oldWidget.runPreferencesOnly == widget.runPreferencesOnly &&
        listEquals(oldWidget.eventRequirements, widget.eventRequirements)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        ref
            .read(onboardingControllerProvider.notifier)
            .initStep(
              profileCompletionOnly: widget.profileCompletionOnly,
              runPreferencesOnly: widget.runPreferencesOnly,
              eventRequirements: widget.eventRequirements,
            ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(onboardingControllerProvider);
    final flowState = OnboardingFlowState.from(
      l10n: context.l10n,
      data: data,
      profileCompletionOnly: widget.profileCompletionOnly,
      runPreferencesOnly: widget.runPreferencesOnly,
      eventRequirements: widget.eventRequirements,
    );
    final onBack = flowState.operationPending || flowState.previousStep == null
        ? null
        : () => ref
              .read(onboardingControllerProvider.notifier)
              .goToStep(flowState.previousStep!);
    final topBar = flowState.topBar;
    final frame = topBar == null
        ? null
        : SetupStepFrame(
            topBar: topBar,
            onBack: topBar.canGoBack ? onBack : null,
          );
    final currentStep = KeyedSubtree(
      key: ValueKey(flowState.step),
      child: OnboardingStepBody(
        step: flowState.step,
        frame: frame,
        profileCompletionOnly: widget.profileCompletionOnly,
        runPreferencesOnly: widget.runPreferencesOnly,
        eventRequirements: widget.eventRequirements,
      ),
    );
    final stepKey = ValueKey(flowState.step);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) {
        if (flowState.operationPending) return;
        final previousStep = flowState.previousStep;
        if (previousStep != null) {
          ref
              .read(onboardingControllerProvider.notifier)
              .goToStep(previousStep);
        }
      },
      // Setup steps own their frame; welcome and the completion gates share
      // the step-flow scaffold.
      child: switch (flowState.step) {
        OnboardingStep.you when frame != null => SetupYouStepBody(
          key: stepKey,
          frame: frame,
          completionOnly: widget.profileCompletionOnly,
          eventRequirements: widget.eventRequirements,
        ),
        OnboardingStep.about when frame != null => SetupAboutStepBody(
          key: stepKey,
          frame: frame,
          completionOnly: widget.profileCompletionOnly,
          eventRequirements: widget.eventRequirements,
        ),
        OnboardingStep.likes when frame != null => SetupLikesStepBody(
          key: stepKey,
          frame: frame,
        ),
        OnboardingStep.city when frame != null => SetupCityStepBody(
          key: stepKey,
          frame: frame,
        ),
        _ => CatchScaffold.stepFlow(
          safeArea: flowState.showsWelcome
              ? CatchScaffoldPlacement.none
              : CatchScaffoldPlacement.all,
          body: flowState.showsWelcome
              ? currentStep
              : Column(
                  children: [
                    if (topBar != null) ...[
                      OnboardingTopBar(state: topBar, onBack: onBack),
                      gapH8,
                    ],
                    Expanded(child: currentStep),
                  ],
                ),
        ),
      },
    );
  }
}

class OnboardingStepBody extends StatelessWidget {
  const OnboardingStepBody({
    super.key,
    required this.step,
    required this.frame,
    required this.profileCompletionOnly,
    required this.runPreferencesOnly,
    this.eventRequirements,
  });

  final OnboardingStep step;

  /// The setup steps' top bar and back; null on welcome.
  final SetupStepFrame? frame;
  final bool profileCompletionOnly;
  final bool runPreferencesOnly;
  final List<String>? eventRequirements;

  @override
  Widget build(BuildContext context) {
    final frame = this.frame;
    if (frame == null || step == OnboardingStep.welcome) {
      return const OnboardingWelcomeBody();
    }
    return switch (step) {
      OnboardingStep.welcome => const OnboardingWelcomeBody(),
      OnboardingStep.you => SetupYouStepBody(
        frame: frame,
        completionOnly: profileCompletionOnly,
        eventRequirements: eventRequirements,
      ),
      OnboardingStep.about => SetupAboutStepBody(
        frame: frame,
        completionOnly: profileCompletionOnly,
        eventRequirements: eventRequirements,
      ),
      OnboardingStep.likes => SetupLikesStepBody(frame: frame),
      OnboardingStep.city => SetupCityStepBody(frame: frame),
      OnboardingStep.photos => OnboardingPhotosBody(
        profileCompletionOnly: profileCompletionOnly,
      ),
      OnboardingStep.prompts => OnboardingProfilePromptsBody(
        profileCompletionOnly: profileCompletionOnly,
      ),
      OnboardingStep.runningPrefs => OnboardingRunningPrefsBody(
        profileCompletionOnly: profileCompletionOnly,
        runPreferencesOnly: runPreferencesOnly,
      ),
    };
  }
}

class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    super.key,
    required this.state,
    required this.onBack,
  });

  final OnboardingTopBarState state;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return CatchStepHeader(
      stepLabelBuilder: catchStepHeaderLabelBuilder(context.l10n),
      compactStepLabelBuilder: catchStepHeaderCompactLabelBuilder(context.l10n),
      title: state.title,
      subtitle: state.subtitle,
      step: state.stepNumber,
      total: state.stepTotal,
      onBack: state.canGoBack ? onBack : null,
    );
  }
}
