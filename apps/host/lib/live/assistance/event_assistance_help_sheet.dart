import 'package:catch_host_app/live/assistance/event_assistance_case_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_cases_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceHelpSheet extends ConsumerWidget {
  const EventAssistanceHelpSheet({
    super.key,
    required this.scope,
    required this.query,
  });
  final EventAssistanceCaseScope scope;
  final EventAssistanceCaseQuery query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventAssistanceCasesProvider(query);
    final page = ref.watch(pageProvider);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventAssistanceCaseEditorProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is AssistanceCaseForm ? state : null;
    final privateReadDenied =
        pageState.error is PermissionException ||
        pageState.error is SignInRequiredException;
    void reload() {
      if (form != null) controller.reload();
      ref.read(pageProvider.notifier).reload();
    }

    return EventAssistanceReviewSheet<EventAssistanceCasesSession>(
      title: context.l10n.eventAssistanceHelpTitle,
      value: form == null || privateReadDenied
          ? page
          : AsyncData(form.review.session),
      canDismiss: state.canDismiss,
      unavailable: state is AssistanceCaseFormUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, session, run, failure) {
        final newer = pageState.isSettledData
            ? pageState.value?.page.cases
                  .where((r) => r.scope == scope)
                  .firstOrNull
            : null;
        final original = form?.result?.view ?? form?.review.request;
        final row =
            newer != null &&
                (original == null ||
                    newer.observedAt >= original.observedAt &&
                        _revision(newer) >= _revision(original))
            ? newer
            : original ??
                  session.page.cases.where((r) => r.scope == scope).firstOrNull;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: context.l10n.eventAssistanceHelpTitle,
            message: context.l10n.eventAssistanceHelpMissing,
            onReload: reload,
          );
        }
        return EventAssistanceHelpForm(
          key: ObjectKey(session),
          item: liveHelpItem(row),
          actorUid: session.account.uid,
          options: session.page.managerOptions,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            session.isCurrent,
          ),
          submittedDecision: form?.decision,
          error: form?.error ?? failure,
          onDecide: row is! AssistanceOpenHostCase
              ? null
              : (decision) => run(() {
                  controller.open(session.review(row));
                  controller.select(decision);
                  return controller.submit();
                }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}

int _revision(AssistanceHostCase row) => switch (row) {
  AssistanceOpenHostCase(:final revision) ||
  AssistanceClosedHostCase(:final revision) ||
  AssistanceStaleHostCase(:final revision) => revision,
  AssistanceLegacyHostCase() => -1,
};
