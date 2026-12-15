import 'package:catch_dating_app/onboarding/presentation/onboarding_flow_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// Where a setup step sits in its flow: the step bar's state and its back.
class SetupStepFrame {
  const SetupStepFrame({required this.topBar, required this.onBack});

  final OnboardingTopBarState topBar;

  /// Null hides back (the first step, or while a save is running).
  final VoidCallback? onBack;
}

/// One setup step, framed like sign-in: a step bar with the question and the
/// progress meter, the step's controls in one reading lane, and the step's
/// action docked above the keyboard. White ground on every width; setup has
/// no navigation, so wider windows centre the same lane.
class SetupStepScreen extends StatelessWidget {
  const SetupStepScreen({
    super.key,
    required this.frame,
    required this.children,
    required this.dock,
  });

  static const bodyKey = ValueKey<String>('setup-step-body');

  final SetupStepFrame frame;
  final List<Widget> children;
  final CatchDock dock;

  @override
  Widget build(BuildContext context) {
    final topBar = frame.topBar;
    final subtitle = topBar.subtitle;
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.step,
          title: topBar.title,
          back: frame.onBack == null
              ? null
              : CatchTopBarBack(onPressed: frame.onBack),
          step: CatchTopBarStep(
            index: topBar.stepNumber,
            total: topBar.stepTotal,
            label: catchStepHeaderLabelBuilder(context.l10n)(
              topBar.stepNumber,
              topBar.stepTotal,
            ),
          ),
        ),
        dock: dock,
        body: CatchPageBody.formStep(
          key: bodyKey,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CatchLayout.maxContentWidth,
              ),
              child: CatchStack(
                gap: CatchStackGap.section,
                align: CatchStackAlign.stretch,
                children: [
                  if (subtitle != null)
                    CatchText(
                      subtitle,
                      variant: CatchTextVariant.body,
                      tone: CatchTextTone.secondary,
                    ),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled group inside a setup step: the label over its controls, then
/// an optional note under them.
class SetupStepSection extends StatelessWidget {
  const SetupStepSection({
    super.key,
    required this.label,
    required this.child,
    this.note,
  });

  final String label;
  final Widget child;

  /// A line under the controls, such as who sees the answer.
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g12,
      align: CatchStackAlign.stretch,
      children: [
        Semantics(
          header: true,
          child: CatchText(label, variant: CatchTextVariant.labelAction),
        ),
        child,
        ?note,
      ],
    );
  }
}
