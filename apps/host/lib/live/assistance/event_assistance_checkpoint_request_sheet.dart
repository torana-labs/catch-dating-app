import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceCheckpointRequestSheet extends ConsumerWidget {
  const EventAssistanceCheckpointRequestSheet({
    super.key,
    required this.scope,
    required this.groupLabel,
  });
  final EventAssistanceCheckpointScope scope;
  final String groupLabel;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceCheckpointRequestProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceCheckpointRequestControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is CheckpointRequestForm ? state : null;
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    Future<void> reviewGuest(String id, String? name) async {
      await showCatchBottomSheet<void>(
        context: context,
        builder: (_) => EventAssistanceVisitSheet(
          scope: EventAssistanceAccountabilityScope(
            group: scope.group,
            attendeeId: id,
            checkpoint: scope.checkpoint,
          ),
          guestName: name ?? context.l10n.eventAssistanceCheckpointUnknownGuest,
        ),
      );
      if (context.mounted) {
        controller.reload();
        ref.read(query.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<EventAssistanceCheckpointRequestSession>(
      title: context.l10n.eventAssistanceCheckpointRequestTitle,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        CheckpointRequestUnavailable(:final error) => error,
        CheckpointRequestIdle() || CheckpointRequestForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final view = form?.result?.view ?? review.view.checkpoint;
        final available = view.availability;
        final members = available is AssistanceCheckpointRoster
            ? available.members
            : const <AssistanceCheckpointMember>[];
        return EventAssistanceCheckpointRequestForm(
          key: ObjectKey(review),
          contextMessage:
              '$groupLabel · ${l10n.eventAssistanceCheckpointDeparture(number: scope.progressRevision)}',
          request: view.request,
          eligibility: view.closeout.value?.eligibility,
          canClose: review.view.canClose,
          canReopen: review.view.canReopen,
          canReassign: review.view.canReassign,
          reporterOptions: review.view.checkpoint.reporterOptions.value,
          checkpointLabel: available is AssistanceCheckpointRoster
              ? available.label
              : null,
          observationSummary: available is AssistanceCheckpointRoster
              ? l10n.eventAssistanceHistoryObserved(
                  count: members.where((m) => m.accountedFor).length,
                  total: members.length,
                )
              : null,
          members: members,
          guestNames: {for (final m in members) m.attendeeId: ?m.displayName},
          reviewableGuestIds: {for (final m in members) m.attendeeId},
          onReviewGuest: (id) => reviewGuest(
            id,
            members.singleWhere((m) => m.attendeeId == id).displayName,
          ),
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          submittedDecision: form?.change?.decision,
          error: form?.error ?? failure,
          onConfirm: (decision) => run(() {
            controller.open(review);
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
