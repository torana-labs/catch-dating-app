import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_step_form.dart';
import 'package:catch_host_app/create/widgets/create_failure_notice.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One step of a new event on a phone: the step top bar (Close on the first
/// step, Back otherwise, "n of 4"), the step's form, and the bar dock with
/// Next or Publish and Finish later. [overlay] is a sheet over the step.
class CreateStepLayout extends StatelessWidget {
  const CreateStepLayout({
    super.key,
    required this.state,
    required this.handlers,
    required this.today,
    this.overlay,
    this.enableNetworkTiles = true,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;
  final DateTime today;
  final Widget? overlay;

  /// False draws the map's no-network fallback (previews and captures).
  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    final step = state.step;
    final closes = step == CreateStep.basics && !state.resumed;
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
          onPressed: handlers.onBack,
        ),
        step: CatchTopBarStep(
          index: step.number,
          total: 4,
          label: context.l10n.hostCreateStepOf(index: step.number),
        ),
      ),
      body: CatchPageBody.sections([
        CreateStepForm(
          state: state,
          handlers: handlers,
          step: step,
          today: today,
          enableNetworkTiles: enableNetworkTiles,
        ),
      ], lane: CatchPageBodySize.reading),
      dock: CatchDock(
        placement: CatchDockPlacement.bar,
        header: CreateFailureNotice.isNeeded(state)
            ? CreateFailureNotice(state: state)
            : null,
        primary: CatchDockAction(
          label: step == CreateStep.plan
              ? context.l10n.hostCreatePublish
              : context.l10n.hostCreateNext,
          loading: state.working,
          onPressed: handlers.onNext,
        ),
        secondary: CatchDockAction(
          label: context.l10n.hostCreateFinishLater,
          loading: state.savingDraft,
          onPressed: handlers.onFinishLater,
        ),
      ),
      overlay: overlay,
    );
  }
}
