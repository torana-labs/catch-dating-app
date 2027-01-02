import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_accountability_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_accountability.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Practice transport adapter; the run/guest pending owner cannot follow a reset.
class EventRehearsalVisitSheet extends ConsumerWidget {
  const EventRehearsalVisitSheet({
    super.key,
    required this.scope,
    required this.guestName,
    this.practiceOperatorId,
  });
  final RehearsalAccountabilityScope scope;
  final String guestName;
  final String? practiceOperatorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventRehearsalAssistanceProvider(
      scope.sessionId,
      practiceOperatorId: practiceOperatorId,
    );
    final page = ref.watch(query);
    final owner = eventRehearsalAccountabilityControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);

    final form = switch (state) {
      final RehearsalAccountabilityForm form => form,
      RehearsalAccountabilityIdle() ||
      RehearsalAccountabilityUnavailable() => null,
    };
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<RehearsalAssistanceReview>(
      title: guestName,
      unavailableTitle: context.l10n.eventAssistanceVisitReview,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        RehearsalAccountabilityUnavailable(:final error) => error,
        RehearsalAccountabilityIdle() || RehearsalAccountabilityForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final row =
            form?.visit ??
            review.snapshot.accountabilityReviews?.rows
                .where((row) => row.scope == scope)
                .firstOrNull;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: guestName,
            message: l10n.eventAssistanceVisitChanged,
            onReload: reload,
          );
        }
        final evidence =
            form?.result?.accountabilityReviews?.rows
                .where((value) => value.scope == scope)
                .firstOrNull
                ?.evidence ??
            row.evidence;
        return EventAssistanceVisitForm(
          key: ObjectKey(review),
          guestName: guestName,
          contextMessage: rehearsalHelpingAs(l10n, review.snapshot.staffReview),
          disposition: evidence.disposition,
          submittedDisposition:
              (form?.change?.command as RehearsalResolveAccountability?)
                  ?.disposition,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly: switch (evidence.availability) {
            RehearsalVisitReady() =>
              row is RehearsalActionableAccountability
                  ? null
                  : l10n.eventAssistanceVisitReadOnly,
            RehearsalVisitUnavailable(:final reason) => switch (reason) {
              RehearsalVisitUnavailableReason.notApplicable =>
                l10n.eventAssistanceVisitNotApplicable,
              RehearsalVisitUnavailableReason.notCheckedIn =>
                l10n.eventAssistanceVisitNotCheckedIn,
              RehearsalVisitUnavailableReason.visitNotRecorded =>
                l10n.eventAssistanceVisitNoVisit,
              RehearsalVisitUnavailableReason.invalidSource =>
                l10n.eventAssistanceVisitChanged,
            },
          },
          error: form?.error ?? failure,
          onResolve: row is RehearsalActionableAccountability
              ? (choice) => run(() {
                  controller.open(review, row);
                  return controller.resolve(choice);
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
