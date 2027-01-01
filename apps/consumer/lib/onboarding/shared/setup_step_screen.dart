import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Where a setup step sits in its flow: the step bar's state and its back.
class SetupStepFrame {
  const SetupStepFrame({required this.topBar, required this.onBack});

  final OnboardingTopBarState topBar;

  /// Null hides back (the first step, or while a save is running).
  final VoidCallback? onBack;
}

/// One setup step, framed like sign-in: a step bar with the question and the
/// progress meter, the step's controls, and the step's action docked above the
/// keyboard. Setup has no navigation, so a wide window shows the phone's one
/// column in its middle: bar, controls and action share their edges.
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
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CatchLayout.stepColumnWidth,
          ),
          child: CatchRoot(
            size: CatchWindowSize.compact,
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
              body: CatchPageBody.sections([
                if (subtitle != null)
                  CatchText(subtitle, tone: CatchTextTone.secondary),
                ...children,
              ], key: bodyKey),
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled group inside a setup step: the label over its controls, then
/// an optional sentence under them, such as who sees the answer.
class SetupStepSection extends StatelessWidget {
  const SetupStepSection({
    super.key,
    required this.label,
    required this.child,
    this.note,
  });

  final String label;
  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      align: CatchStackAlign.stretch,
      children: [
        Semantics(
          header: true,
          child: CatchText(label, variant: CatchTextVariant.labelAction),
        ),
        child,
        if (note case final note?)
          CatchText(
            note,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}
