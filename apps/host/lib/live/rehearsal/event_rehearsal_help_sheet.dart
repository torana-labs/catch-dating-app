import 'package:catch_host_app/live/assistance/event_assistance_help_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_help_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_help_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_help_requests.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalHelpSheet extends ConsumerWidget {
  const EventRehearsalHelpSheet({
    super.key,
    required this.scope,
    this.practiceOperatorId,
  });
  final RehearsalHelpScope scope;
  final String? practiceOperatorId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventRehearsalAssistanceProvider(
      scope.sessionId,
      practiceOperatorId: practiceOperatorId,
    );
    final page = ref.watch(pageProvider);
    final owner = eventRehearsalHelpControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is RehearsalHelpForm ? state : null;
    final privateReadDenied =
        page.error is PermissionException ||
        page.error is SignInRequiredException;
    void reload() {
      if (form != null) controller.reload();
      ref.read(pageProvider.notifier).reload();
    }

    return EventAssistanceReviewSheet<RehearsalAssistanceReview>(
      title: context.l10n.eventAssistanceHelpTitle,
      value: form == null || privateReadDenied ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: state is RehearsalHelpFormUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final snapshot = form?.result ?? review.snapshot;
        final row =
            snapshot.helpRequests?.cases
                .where((r) => rehearsalHelpScope(snapshot, r) == scope)
                .firstOrNull ??
            form?.request;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: l10n.eventAssistanceHelpTitle,
            message: l10n.eventAssistanceHelpMissing,
            onReload: reload,
          );
        }
        final manager = review.snapshot.staffReview?.isManager != false;
        return EventAssistanceHelpForm(
          key: ObjectKey(review),
          item: practiceHelpItem(row),
          actorUid: review.account.uid,
          options: review.snapshot.helpRequests?.managerOptions,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly: manager ? null : l10n.eventAssistanceHelpPracticeHost,
          submittedDecision: form?.decision,
          error: form?.error ?? failure,
          onDecide: row is! RehearsalOpenHelpCase || !manager
              ? null
              : (decision) => run(() {
                  controller.open(review, row);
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
