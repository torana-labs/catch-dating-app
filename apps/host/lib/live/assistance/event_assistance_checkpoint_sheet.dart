import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceCheckpointSheet extends ConsumerWidget {
  const EventAssistanceCheckpointSheet({
    super.key,
    required this.scope,
    required this.groupLabel,
  });
  final EventAssistanceCheckpointScope scope;
  final String groupLabel;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceCheckpointProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceCheckpointControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is CheckpointForm ? state : null;
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    Future<void> manageRequest() async {
      await showCatchBottomSheet<void>(
        context: context,
        builder: (_) => EventAssistanceCheckpointRequestSheet(
          scope: scope,
          groupLabel: groupLabel,
        ),
      );
      if (context.mounted) {
        controller.reload();
        ref.read(query.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<EventAssistanceCheckpointSession>(
      title: context.l10n.eventAssistanceCheckpointTitle,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        CheckpointUnavailable(:final error) => error,
        CheckpointIdle() || CheckpointForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final view = form?.result?.view ?? review.view;
        final available = view.availability;
        return EventAssistanceCheckpointForm(
          key: ObjectKey(review),
          availability: available,
          names: {
            if (available is AssistanceCheckpointRoster)
              for (final m in available.members) m.attendeeId: ?m.displayName,
          },
          contextMessage:
              '$groupLabel · ${l10n.eventAssistanceCheckpointDeparture(number: view.scope.progressRevision)}',
          canReport: review.view.canReport,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          submittedObservation: form?.change?.decision,
          error: form?.error ?? failure,
          requestMessage: assistanceCheckpointRequestCopy(l10n, view.request),
          onConfirm: (observation) => run(() {
            controller.open(review);
            controller.select(observation);
            return controller.submit();
          }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onManageRequest: scope.group.asStaff ? null : manageRequest,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
