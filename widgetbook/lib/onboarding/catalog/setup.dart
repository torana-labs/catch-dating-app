import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_about_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_city_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_likes_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_you_step.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/phone_preview.dart';
import 'scope.dart';

/// The frame [OnboardingScreen] hands a step, in the standard flow unless
/// [entryMode] says otherwise.
SetupStepFrame widgetbookSetupFrame(
  BuildContext context,
  OnboardingStep step, {
  OnboardingEntryMode entryMode = OnboardingEntryMode.standard,
}) {
  return SetupStepFrame(
    topBar: OnboardingTopBarState.from(
      l10n: context.l10n,
      step: step,
      entryMode: entryMode,
      canGoBack: step != OnboardingStep.you,
    ),
    onBack: step == OnboardingStep.you ? null : () {},
  );
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.label,
    required this.step,
    required this.builder,
    this.mode = WidgetbookOnboardingMode.idle,
    this.textScale,
  });

  final String label;
  final OnboardingStep step;
  final WidgetbookOnboardingMode mode;
  final double? textScale;
  final Widget Function(SetupStepFrame frame) builder;

  @override
  Widget build(BuildContext context) {
    final scoped = WidgetbookOnboardingScope(
      mode: mode,
      child: Builder(
        builder: (context) => builder(widgetbookSetupFrame(context, step)),
      ),
    );
    return WidgetbookPhoneStateCard(
      label: label,
      child: WidgetbookMaterialPhoneFrame(
        child: textScale == null
            ? scoped
            : WidgetbookPhoneMediaOverride(textScale: textScale, child: scoped),
      ),
    );
  }
}

@widgetbook.UseCase(
  name: 'Setup 1 · You',
  type: SetupYouStepBody,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupYouStepStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'SetupYouStepBody',
    children: [
      _SetupCard(
        label: 'empty',
        step: OnboardingStep.you,
        builder: (frame) => SetupYouStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'prefilled draft',
        step: OnboardingStep.you,
        mode: WidgetbookOnboardingMode.youPrefilled,
        builder: (frame) => SetupYouStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'birthday for an 18+ booking',
        step: OnboardingStep.you,
        builder: (frame) => SetupYouStepBody(
          frame: frame,
          completionOnly: true,
          eventRequirements: const ['ageRestricted'],
        ),
      ),
      _SetupCard(
        label: 'text scale 2',
        step: OnboardingStep.you,
        mode: WidgetbookOnboardingMode.youPrefilled,
        textScale: 2,
        builder: (frame) => SetupYouStepBody(frame: frame),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Setup 2 · About',
  type: SetupAboutStepBody,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupAboutStepStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'SetupAboutStepBody',
    children: [
      _SetupCard(
        label: 'nothing picked',
        step: OnboardingStep.about,
        mode: WidgetbookOnboardingMode.about,
        builder: (frame) => SetupAboutStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'filled',
        step: OnboardingStep.about,
        mode: WidgetbookOnboardingMode.aboutSelected,
        builder: (frame) => SetupAboutStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'balanced booking only',
        step: OnboardingStep.about,
        mode: WidgetbookOnboardingMode.about,
        builder: (frame) => SetupAboutStepBody(
          frame: frame,
          completionOnly: true,
          eventRequirements: const ['cohortRestricted'],
        ),
      ),
      _SetupCard(
        label: 'booking with a limit for women or men',
        step: OnboardingStep.about,
        mode: WidgetbookOnboardingMode.about,
        builder: (frame) => SetupAboutStepBody(
          frame: frame,
          completionOnly: true,
          eventRequirements: const ['genderRestricted'],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Setup 3 · Likes',
  type: SetupLikesStepBody,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupLikesStepStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'SetupLikesStepBody',
    children: [
      _SetupCard(
        label: 'nothing picked',
        step: OnboardingStep.likes,
        mode: WidgetbookOnboardingMode.likes,
        builder: (frame) => SetupLikesStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'two picked',
        step: OnboardingStep.likes,
        mode: WidgetbookOnboardingMode.likesPicked,
        builder: (frame) => SetupLikesStepBody(frame: frame),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Setup 4 · City',
  type: SetupCityStepBody,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupCityStepStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'SetupCityStepBody',
    children: [
      _SetupCard(
        label: 'live city picked',
        step: OnboardingStep.city,
        mode: WidgetbookOnboardingMode.city,
        builder: (frame) => SetupCityStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'nothing picked',
        step: OnboardingStep.city,
        mode: WidgetbookOnboardingMode.likesPicked,
        builder: (frame) => SetupCityStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'saving',
        step: OnboardingStep.city,
        mode: WidgetbookOnboardingMode.saveProfilePending,
        builder: (frame) => SetupCityStepBody(frame: frame),
      ),
      _SetupCard(
        label: 'save error',
        step: OnboardingStep.city,
        mode: WidgetbookOnboardingMode.saveProfileError,
        builder: (frame) => SetupCityStepBody(frame: frame),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Frame',
  type: SetupStepScreen,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupStepScreenStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'SetupStepScreen',
    children: [
      WidgetbookPhoneStateCard(
        label: 'group with a note',
        child: WidgetbookMaterialPhoneFrame(
          child: Builder(
            builder: (context) => SetupStepScreen(
              frame: widgetbookSetupFrame(context, OnboardingStep.likes),
              dock: const CatchDock(primary: CatchDockAction(label: 'Next')),
              children: const [
                SetupStepSection(
                  label: 'When are you usually free?',
                  note: CatchText(
                    'Pick any that fit.',
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                  child: CatchText('Chips go here.'),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Section',
  type: SetupStepSection,
  path: '[P1 product surfaces]/Onboarding/Setup',
)
Widget setupStepSectionStates(BuildContext context) {
  return const WidgetbookWrapCatalogFrame(
    title: 'SetupStepSection',
    children: [
      WidgetbookPhoneStateCard(
        label: 'label and control',
        child: SetupStepSection(
          label: 'Gender',
          child: CatchText('Choice chips go here.'),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'with a note',
        child: SetupStepSection(
          label: 'When are you usually free?',
          note: CatchText(
            'Pick any that fit.',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          child: CatchText('Choice chips go here.'),
        ),
      ),
    ],
  );
}
