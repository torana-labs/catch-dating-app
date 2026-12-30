import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_whats_left_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A draft opened again on a phone: where it is kept, what is left and what
/// is done, with Carry on for the first thing left and Finish later.
class CreateWhatsLeftScreen extends StatelessWidget {
  const CreateWhatsLeftScreen({
    super.key,
    required this.state,
    required this.handlers,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = state.working || state.savingDraft;
    final onlyHere = state.eventId == null;
    final next = createNeeds(
      state,
    ).where((need) => need.step != null).firstOrNull;
    return CatchScreen(
      key: const ValueKey<String>('create-whats-left'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        kicker: onlyHere
            ? l10n.hostCreateDraftOnPhone
            : l10n.hostCreateDraftForTeam,
        title: l10n.hostCreateDraftTitle,
        back: CatchTopBarBack(
          label: l10n.hostCreateClose,
          close: true,
          onPressed: state.working ? null : handlers.onBack,
        ),
      ),
      body: CatchPageBody(
        child: CreateWhatsLeftBody(
          state: state,
          onStep: handlers.onStep,
          onNeed: handlers.onNeed ?? (_) {},
          onRetryPhotos: handlers.onRetryPhotos,
          onDelete: onlyHere ? handlers.onDeleteDraft : null,
        ),
      ),
      dock: CatchDock(
        placement: CatchDockPlacement.bar,
        primary: CatchDockAction(
          key: const ValueKey<String>('create-carry-on'),
          label: next == null
              ? l10n.hostCreateCheckAndPublish
              : l10n.hostCreateCarryOn,
          onPressed: busy
              ? null
              : () => next == null
                    ? handlers.onStep(CreateStep.plan)
                    : handlers.onNeed?.call(next),
        ),
        secondary: CatchDockAction(
          label: l10n.hostCreateFinishLater,
          loading: state.savingDraft,
          onPressed: busy ? null : handlers.onFinishLater,
        ),
      ),
    );
  }
}
