import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_senders.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The live settings boundary keeps an unresolved command across sheet closure.
class EventAssistanceRuntimeSheet extends ConsumerWidget {
  const EventAssistanceRuntimeSheet({super.key, required this.scope});
  final EventAssistanceRuntimeScope scope;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventAssistanceRuntimeProvider(scope);
    final page = ref.watch(pageProvider);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventAssistanceRuntimeEditorProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is AssistanceRuntimeForm ? state : null;
    final denied =
        pageState.error is PermissionException ||
        pageState.error is SignInRequiredException ||
        pageState.error is AppException &&
            {
              'permission-denied',
              'unauthenticated',
              'sign-in-required',
            }.contains((pageState.error! as AppException).code);
    void reload() {
      if (form?.canReload ?? false) {
        controller.reload();
      } else {
        ref.read(pageProvider.notifier).reload();
      }
      // The senders come from their own callable, not the listener.
      ref.invalidate(eventAssistanceRuntimeSendersProvider);
    }

    return EventAssistanceReviewSheet<AssistanceRuntimeSession>(
      title: context.l10n.eventAssistanceRuntimeTitle,
      value: form == null || denied ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: state is AssistanceRuntimeFormUnavailable
          ? state.error
          : null,
      onReload: reload,
      builder: (context, session, run, failure) {
        final fresh = pageState.isSettledData ? pageState.value : null;
        final review = form == null || form.phase == EventAssistancePhase.ready
            ? fresh ?? session
            : form.review;
        final directory = ref.watch(
          eventAssistanceRuntimeSendersProvider(review),
        );
        final reviewController = ref.read(
          eventAssistanceRuntimeEditorProvider(review.view.scope).notifier,
        );
        final base = form?.result?.view ?? review.view;
        final saved = form?.phase == EventAssistancePhase.saved;
        final view =
            saved &&
                fresh != null &&
                fresh.view.serverTime >= base.serverTime &&
                fresh.view.revision >= base.revision
            ? fresh.view
            : base;
        final phase = (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
          review.isCurrent,
        );
        final pending =
            phase == EventAssistancePhase.submitting ||
            phase == EventAssistancePhase.retryRequired;
        if (directory.loading && phase == EventAssistancePhase.ready) {
          return CatchSheet.sections([
            CatchSection(
              more: CatchSectionMore(
                label: context.l10n.hostEventsStillLoading,
                status: CatchButtonStatus.loading,
                onPressed: () {},
              ),
              children: const [],
            ),
          ], title: context.l10n.eventAssistanceRuntimeTitle);
        }
        final known = review.view.senderSetup?.choices;
        return EventAssistanceRuntimeForm(
          key: ObjectKey(review),
          view: view,
          choices:
              (saved
                  ? fresh?.view.senderSetup?.choices ??
                        form?.change?.senders ??
                        known
                  : pending
                  ? form?.change?.senders ?? known
                  : directory.choices) ??
              [],
          phase: phase,
          sendersKnown: directory.isCurrent,
          submitted: form?.phase == EventAssistancePhase.ready
              ? null
              : form?.decision,
          error: pageState.error ?? form?.error ?? failure ?? directory.error,
          onConfigure: (draft) => run(() {
            final choices = directory.requireReview(review);
            reviewController.open(review);
            reviewController.select(
              AssistanceRuntimeConfigure(
                draft.configurationFor(review.view, choices),
              ),
              senders: directory,
            );
            return reviewController.submit();
          }),
          onPause: () => run(() {
            reviewController.open(review);
            reviewController.select(const AssistanceRuntimePause());
            return reviewController.submit();
          }),
          onRetry: () => run(reviewController.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
