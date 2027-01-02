import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_movement_command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Reuses the live atomic visit UI with original-departure practice evidence.
class EventRehearsalCheckpointVisitSheet extends ConsumerWidget {
  const EventRehearsalCheckpointVisitSheet({
    super.key,
    required this.selection,
    required this.attendeeId,
    required this.guestName,
  });
  final RehearsalMovementSelection selection;
  final String attendeeId, guestName;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventRehearsalMovementProvider(selection);
    final page = ref.watch(query);
    final owner = eventRehearsalMovementControllerProvider(selection.scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final candidate = state is RehearsalMovementForm ? state : null;
    final command = candidate?.change?.command;
    final sameVisit =
        command is RehearsalResolveCheckpointVisit &&
        command.selectedRevision == selection.progressRevision &&
        command.visit.attendeeId == attendeeId;
    final pendingOther =
        !sameVisit &&
        candidate != null &&
        (candidate.phase == EventAssistancePhase.submitting ||
            candidate.canRetry ||
            candidate.canReload && candidate.error != null);
    final form = sameVisit ? candidate : null;
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    if (pendingOther) {
      return EventRehearsalPendingSheet(
        title: guestName,
        actionLabel: candidate.canReload
            ? context.l10n.eventAssistanceVisitReload
            : null,
        onAction: candidate.canReload ? controller.reload : null,
        phase: candidate.phase,
        error: candidate.error,
        canDismiss: state.canDismiss,
      );
    }
    return EventAssistanceReviewSheet<RehearsalMovementPage>(
      title: guestName,
      unavailableTitle: context.l10n.eventAssistanceVisitReview,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        RehearsalMovementUnavailable(:final error) => error,
        RehearsalMovementIdle() || RehearsalMovementForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final snapshot = form?.result?.movementReview ?? review.snapshot;
        final row = snapshot.checkpoint?.accountabilityReviews.value
            ?.where((r) => r.attendeeId == attendeeId)
            .firstOrNull;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: guestName,
            message: l10n.eventAssistanceCheckpointVisitUnknown,
            onReload: reload,
          );
        }
        final availability = row.availability;
        return EventAssistanceVisitForm(
          key: ObjectKey(review),
          guestName: guestName,
          contextMessage:
              '${rehearsalTripLabel(l10n, snapshot, selection.progressRevision!)}\n'
              '${l10n.eventAssistanceVisitCheckpointContext}',
          disposition: row.disposition,
          submittedDisposition: sameVisit ? command.disposition : null,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly: row.canResolve
              ? null
              : availability is AssistanceAccountabilityUnavailable
              ? assistanceVisitUnavailableCopy(l10n, availability.reason)
              : l10n.eventAssistanceVisitReadOnly,
          error: form?.error ?? failure,
          onResolve: row.canResolve
              ? (choice) => run(() {
                  controller.open(review);
                  return controller.submit(
                    RehearsalResolveCheckpointVisit(
                      snapshot: review.snapshot,
                      visit: row,
                      disposition: choice,
                    ),
                  );
                })
              : null,
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
