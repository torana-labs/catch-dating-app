import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_preview.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_whats_left_body.dart';
import 'package:catch_host_app/create/widgets/create_failure_notice.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A draft opened again on a phone: where it is kept, what is left and what
/// is done, with Carry on for the first thing left, or Publish once nothing
/// is, and Finish later. While a
/// saved event is read, and when it can't be, it says so here.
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
    final onlyHere = state.eventId == null && !state.loadingSaved;
    final savedError = state.savedError;
    final needs = createNeeds(state);
    final next = needs.where((need) => need.step != null).firstOrNull;
    final preview = CreatePreview.of(context, state);
    final name = (state.draft.name ?? '').trim();
    return CatchScreen(
      key: const ValueKey<String>('create-whats-left'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        // The event's own page says it in the same places.
        kicker: [
          l10n.hostCreateDraftTitle,
          if (onlyHere)
            l10n.hostCreateDraftOnPhone
          else
            l10n.hostCreateDraftForTeam,
        ].join(' · '),
        title: name.isEmpty ? l10n.hostCreateUntitled : name,
        // Once both are set, the step's own row says them.
        status: needs.any((need) => need.step == CreateStep.when)
            ? '${preview.when} · ${preview.placeName}'
            : null,
        back: CatchTopBarBack(
          label: l10n.hostCreateClose,
          close: true,
          onPressed: handlers.onBack,
        ),
      ),
      body: CatchDataBody<CreateFlowState>(
        data: state.loadingSaved
            ? const CatchData.loading()
            : savedError != null
            ? catchDataFailed(
                context,
                savedError,
                failed: l10n.hostEventsWorkspaceErrorTitle,
                errorContext: AppErrorContext.event,
                onRetry: handlers.onRetrySaved,
              )
            : CatchData.ready(state),
        sample: state,
        lane: CatchPageBodySize.reading,
        sectionsBuilder: (state) => [
          CreateWhatsLeftBody(
            state: state,
            onStep: handlers.onStep,
            onNeed: handlers.onNeed ?? (_) {},
            onRetryPhotos: handlers.onRetryPhotos,
            onDelete: onlyHere ? handlers.onDeleteDraft : null,
          ),
        ],
      ),
      dock: state.loadingSaved || savedError != null
          ? null
          : CatchDock(
              placement: CatchDockPlacement.bar,
              header: CreateFailureNotice.isNeeded(state)
                  ? CreateFailureNotice(state: state)
                  : null,
              primary: CatchDockAction(
                key: const ValueKey<String>('create-carry-on'),
                label: next == null
                    ? l10n.hostCreatePublish
                    : l10n.hostCreateCarryOn,
                loading: state.working,
                onPressed: () => next == null
                    ? handlers.onNext()
                    : handlers.onNeed?.call(next),
              ),
              secondary: CatchDockAction(
                label: l10n.hostCreateFinishLater,
                loading: state.savingDraft,
                onPressed: handlers.onFinishLater,
              ),
            ),
    );
  }
}
