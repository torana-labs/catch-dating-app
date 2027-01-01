import 'dart:async';

import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_profile_prompts_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_about_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_city_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_likes_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_you_step.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.profileCompletionOnly = false,
    this.eventRequirements,
    this.completionReason,
  });

  final bool profileCompletionOnly;
  final List<String>? eventRequirements;

  /// What a completion visit is for, which its page then says.
  final ProfileCompletionReason? completionReason;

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
              eventRequirements: widget.eventRequirements,
            ),
      );
    });
  }

  @override
  void didUpdateWidget(covariant OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileCompletionOnly == widget.profileCompletionOnly &&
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
      eventRequirements: widget.eventRequirements,
      completionReason: widget.completionReason,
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
      child: OnboardingStepBody(
        key: ValueKey(flowState.step),
        step: flowState.step,
        frame: frame,
        profileCompletionOnly: widget.profileCompletionOnly,
        eventRequirements: widget.eventRequirements,
        hasCompletionReason: widget.completionReason != null,
      ),
    );
  }
}

/// One onboarding step in its own frame: welcome is the sign-in screen, every other step
/// in the setup step frame with its step bar and dock.
class OnboardingStepBody extends StatelessWidget {
  const OnboardingStepBody({
    super.key,
    required this.step,
    required this.frame,
    required this.profileCompletionOnly,
    this.eventRequirements,
    this.hasCompletionReason = false,
  });

  final OnboardingStep step;

  /// The setup steps' top bar and back; null on welcome.
  final SetupStepFrame? frame;
  final bool profileCompletionOnly;
  final List<String>? eventRequirements;

  /// Whether the frame's header says what a completion visit is for.
  final bool hasCompletionReason;

  @override
  Widget build(BuildContext context) {
    final frame = this.frame;
    // Welcome means the person has to sign in (again): the sign-in screen.
    if (frame == null || step == OnboardingStep.welcome) {
      return const AuthScreen();
    }
    return switch (step) {
      OnboardingStep.welcome => const AuthScreen(),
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
        frame: frame,
        profileCompletionOnly: profileCompletionOnly,
        hasCompletionReason: hasCompletionReason,
      ),
      OnboardingStep.prompts => OnboardingProfilePromptsBody(frame: frame),
    };
  }
}
