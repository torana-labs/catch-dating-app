import 'package:catch_host_app/live/assistance/event_assistance_accountability_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_accountability_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Live transport adapter for the shared atomic visit controls.
class EventAssistanceVisitSheet extends ConsumerWidget {
  const EventAssistanceVisitSheet({
    super.key,
    required this.scope,
    required this.guestName,
  });
  final EventAssistanceAccountabilityScope scope;
  final String guestName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceAccountabilityProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceAccountabilityControllerProvider(scope.guest);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);

    final form = switch (state) {
      final AccountabilityForm form => form,
      AccountabilityIdle() || AccountabilityUnavailable() => null,
    };
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<EventAssistanceAccountabilitySession>(
      title: guestName,
      unavailableTitle: context.l10n.eventAssistanceVisitReview,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        AccountabilityUnavailable(:final error) => error,
        AccountabilityIdle() || AccountabilityForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final view = form?.result?.view ?? review.view;
        final availability = view.availability;
        return EventAssistanceVisitForm(
          key: ObjectKey(review),
          guestName: guestName,
          disposition: view.disposition,
          contextMessage: view.scope.checkpoint == null
              ? null
              : context.l10n.eventAssistanceVisitCheckpointContext,
          submittedDisposition: form?.change?.disposition,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly: view.canResolve
              ? null
              : availability is AssistanceAccountabilityUnavailable
              ? assistanceVisitUnavailableCopy(
                  context.l10n,
                  availability.reason,
                )
              : context.l10n.eventAssistanceVisitReadOnly,
          error: form?.error ?? failure,
          onResolve: (choice) => run(() {
            controller.open(review);
            controller.select(choice);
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
