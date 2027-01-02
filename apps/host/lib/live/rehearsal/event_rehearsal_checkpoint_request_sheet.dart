import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_checkpoint_visit_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_movement_command.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalCheckpointRequestSheet extends ConsumerWidget {
  const EventRehearsalCheckpointRequestSheet({
    super.key,
    required this.selection,
  });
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
        command is RehearsalManageCheckpoint &&
        command.selectedRevision == selection.progressRevision;
    final pendingOther =
        !sameReport &&
        candidate != null &&
        (candidate.phase == EventAssistancePhase.submitting ||
            candidate.canRetry ||
            candidate.canReload && candidate.error != null);
    final form = sameReport ? candidate : null;
    Future<void> reviewGuest(String id, String name) async {
      await showCatchBottomSheet<void>(
        context: context,
        builder: (_) => EventRehearsalCheckpointVisitSheet(
          selection: selection,
          attendeeId: id,
          guestName: name,
        ),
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
      final visit =
          !candidate.canReload &&
              command is RehearsalResolveCheckpointVisit &&
              command.selectedRevision == selection.progressRevision
          ? command
          : null;
      return EventRehearsalPendingSheet(
        title: context.l10n.eventAssistanceCheckpointRequestTitle,
        actionKey: visit == null
            ? null
            : const ValueKey('checkpoint.visit.pending'),
        actionLabel: candidate.canReload
            ? context.l10n.eventAssistanceVisitReload
            : visit == null
            ? context.l10n.eventAssistanceGroupRetry
            : context.l10n.eventAssistanceCheckpointVisitReview,
        onAction: candidate.canReload
            ? controller.reload
            : !candidate.canRetry
            ? null
            : visit == null
            // The editor keeps the outcome, failure included, in its state.
            ? () => controller.retry().ignore()
            : () => unawaited(
                reviewGuest(
                  visit.visit.attendeeId,
                  visit.snapshot.checkpoint!.departure.roster!.members
                      .singleWhere(
                        (m) => m.attendeeId == visit.visit.attendeeId,
                      )
                      .displayName,
                ),
              ),
        phase: candidate.phase,
        error: candidate.error,
        canDismiss: state.canDismiss,
      );
    }
    return EventAssistanceReviewSheet<RehearsalMovementPage>(
      title: context.l10n.eventAssistanceCheckpointRequestTitle,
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
            title: l10n.eventAssistanceCheckpointRequestTitle,
            message: l10n.eventAssistanceCheckpointNoDestination,
            onReload: reload,
          );
        }
        final permissions = RehearsalCheckpointRequestPermissions(snapshot);
        final available = checkpoint.availability;
        final members = available is AssistanceCheckpointRoster
            ? available.members
            : const <AssistanceCheckpointMember>[];
        final names = {
          for (final m
              in checkpoint.departure.roster?.members ??
                  <RehearsalDepartureMember>[])
            m.attendeeId: m.displayName,
        };
        return EventAssistanceCheckpointRequestForm(
          key: ObjectKey(review),
          request: checkpoint.request,
          eligibility: checkpoint.closeout.value?.eligibility,
          canClose: permissions.canClose,
          canReopen: permissions.canReopen,
          canReassign: permissions.canReassign,
          reporterOptions: snapshot.checkpoint?.reporterOptions.value,
          checkpointLabel: available is AssistanceCheckpointRoster
              ? available.label
              : null,
          observationSummary: available is AssistanceCheckpointRoster
              ? l10n.eventAssistanceHistoryObserved(
                  count: members.where((m) => m.accountedFor).length,
                  total: members.length,
                )
              : null,
          contextMessage: rehearsalTripLabel(
            l10n,
            snapshot,
            checkpoint.progressRevision,
          ),
          members: members,
          guestNames: names,
          reviewableGuestIds: {
            for (final r
                in checkpoint.accountabilityReviews.value ??
                    <RehearsalCheckpointVisitReview>[])
              if (r.canResolve) r.attendeeId,
          },
          onReviewGuest: (id) => reviewGuest(id, names[id]!),
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          submittedDecision: sameReport ? command.decision : null,
          error: form?.error ?? failure,
          onConfirm: (decision) => run(() {
            controller.open(review);
            return controller.submit(
              RehearsalManageCheckpoint(snapshot: snapshot, decision: decision),
            );
          }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
