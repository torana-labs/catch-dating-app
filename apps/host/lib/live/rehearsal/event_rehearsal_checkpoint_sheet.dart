import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_checkpoint_request_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_movement_command.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalCheckpointSheet extends ConsumerWidget {
  const EventRehearsalCheckpointSheet({super.key, required this.selection});
  final RehearsalMovementSelection selection;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventRehearsalMovementProvider(selection);
    final page = ref.watch(query);
    final owner = eventRehearsalMovementControllerProvider(selection.scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final candidate = state is RehearsalMovementForm ? state : null;
    final command = candidate?.change?.command;
    final sameReport =
        command is RehearsalRecordCheckpoint &&
        command.selectedRevision == selection.progressRevision;
    final pendingOther =
        !sameReport &&
        candidate != null &&
        (candidate.phase == EventAssistancePhase.submitting ||
            candidate.canRetry ||
            candidate.canReload && candidate.error != null);
    final form = sameReport ? candidate : null;
    Future<void> manageRequest() async {
      await showCatchBottomSheet<void>(
        context: context,
        builder: (_) =>
            EventRehearsalCheckpointRequestSheet(selection: selection),
      );
      if (context.mounted) {
        controller.reload();
        ref.read(query.notifier).reload();
      }
    }

    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    if (pendingOther) {
      final request =
          !candidate.canReload &&
          (command is RehearsalManageCheckpoint ||
              command is RehearsalResolveCheckpointVisit) &&
          command?.selectedRevision == selection.progressRevision;
      return EventRehearsalPendingSheet(
        title: context.l10n.eventAssistanceCheckpointTitle,
        actionKey: request ? const ValueKey('checkpoint.manageRequest') : null,
        actionLabel: request
            ? context.l10n.eventAssistanceCheckpointRequestManage
            : candidate.canReload
            ? context.l10n.eventAssistanceVisitReload
            : context.l10n.eventAssistanceGroupRetry,
        onAction: candidate.canReload
            ? controller.reload
            : !candidate.canRetry
            ? null
            : request
            ? () => unawaited(manageRequest())
            // The editor keeps the outcome, failure included, in its state.
            : () => controller.retry().ignore(),
        phase: candidate.phase,
        error: candidate.error,
        canDismiss: state.canDismiss,
      );
    }
    return EventAssistanceReviewSheet<RehearsalMovementPage>(
      title: context.l10n.eventAssistanceCheckpointTitle,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        RehearsalMovementUnavailable(:final error) => error,
        RehearsalMovementIdle() || RehearsalMovementForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final snapshot = review.snapshot;
        final checkpoint =
            form?.result?.movementReview?.checkpoint ?? snapshot.checkpoint;
        if (checkpoint == null) {
          return EventAssistanceMissingSheet(
            title: l10n.eventAssistanceCheckpointTitle,
            message: l10n.eventAssistanceCheckpointNoDestination,
            onReload: reload,
          );
        }
        return EventAssistanceCheckpointForm(
          key: ObjectKey(review),
          availability: checkpoint.availability,
          names: {
            for (final m
                in checkpoint.departure.roster?.members ??
                    <RehearsalDepartureMember>[])
              m.attendeeId: m.displayName,
          },
          contextMessage: rehearsalTripLabel(
            l10n,
            snapshot,
            checkpoint.progressRevision,
          ),
          canReport: snapshot.canReport,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          submittedObservation: sameReport ? command.observation : null,
          error: form?.error ?? failure,
          requestMessage: assistanceCheckpointRequestCopy(
            l10n,
            checkpoint.request,
          ),
          onConfirm: (observation) => run(() {
            controller.open(review);
            return controller.submit(
              RehearsalRecordCheckpoint(
                snapshot: snapshot,
                observation: observation,
              ),
            );
          }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onManageRequest: manageRequest,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
