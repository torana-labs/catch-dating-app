import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One phone step: the step top bar (Close on the first step of a new
/// event, Back otherwise, "n of 4"), the body, and the bar dock with Next or
/// Publish and Finish later. [overlay] is a contained sheet over the step.
class CreateStepLayout extends StatelessWidget {
  const CreateStepLayout({
    super.key,
    required this.state,
    required this.handlers,
    required this.body,
    this.overlay,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;
  final Widget body;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final step = state.step;
    final closes = step == CreateStep.basics && !state.resumed;
    final busy = state.working || state.savingDraft;
    return CatchScreen(
      key: ValueKey<String>('create-step-${step.name}'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.step,
        title: context.l10n.hostCreateStepTitle(step: step.name),
        back: CatchTopBarBack(
          label: closes
              ? context.l10n.hostCreateClose
              : context.l10n.hostCreateBack,
          close: closes,
          onPressed: state.working ? null : handlers.onBack,
        ),
        step: CatchTopBarStep(
          index: step.number,
          total: 4,
          label: context.l10n.hostCreateStepOf(index: step.number),
        ),
      ),
      body: CatchPageBody(child: body),
      dock: CatchDock(
        placement: CatchDockPlacement.bar,
        primary: CatchDockAction(
          label: step == CreateStep.plan
              ? context.l10n.hostCreatePublish
              : context.l10n.hostCreateNext,
          loading: state.working,
          onPressed: busy ? null : handlers.onNext,
        ),
        secondary: CatchDockAction(
          label: context.l10n.hostCreateFinishLater,
          loading: state.savingDraft,
          onPressed: busy ? null : handlers.onFinishLater,
        ),
      ),
      overlay: overlay,
    );
  }
}
