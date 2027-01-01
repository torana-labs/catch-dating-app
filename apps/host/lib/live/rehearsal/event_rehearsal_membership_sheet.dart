import 'package:catch_host_app/live/assistance/event_assistance_membership_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_membership_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_membership.dart';
import 'package:catch_live/domain/event_rehearsal_membership_receivers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Synthetic adapter for the same group controls, fixed to the original run.
class EventRehearsalMembershipSheet extends ConsumerWidget {
  const EventRehearsalMembershipSheet({
    super.key,
    required this.scope,
    required this.guestName,
    this.practiceOperatorId,
  });
  final RehearsalMembershipScope scope;
  final String guestName;
  final String? practiceOperatorId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventRehearsalAssistanceProvider(
      scope.sessionId,
      practiceOperatorId: practiceOperatorId,
    );
    final page = ref.watch(query);
    final owner = eventRehearsalMembershipControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = switch (state) {
      final RehearsalMembershipForm form => form,
      _ => null,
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
      unavailableTitle: context.l10n.eventAssistanceGroupReview,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        RehearsalMembershipUnavailable(:final error) => error,
        RehearsalMembershipIdle() || RehearsalMembershipForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final row =
            form?.membership ??
            review.snapshot.membershipReviews?.rows
                .where((r) => r.scope == scope)
                .firstOrNull;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: guestName,
            message: l10n.eventAssistanceGroupChanged,
            onReload: reload,
          );
        }
        return EventAssistanceMembershipForm(
          key: ObjectKey(review),
          guestName: guestName,
          facts:
              form?.result?.membershipReviews?.rows
                  .where((r) => r.scope == scope)
                  .firstOrNull
                  ?.facts ??
              row.facts,
          actorUid: row.actorUid,
          handoverReview: rehearsalMembershipReceivers(
            review.snapshot.session,
            row,
          ),
          contextMessage: rehearsalHelpingAs(l10n, review.snapshot.staffReview),
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly:
              row.availability == RehearsalMembershipAvailability.notApplicable
              ? l10n.eventAssistanceGroupNotApplicable
              : null,
          submittedDecision:
              (form?.change?.command as RehearsalTransferGroup?)?.decision,
          error: form?.error ?? failure,
          onDecide: (choice) => run(() {
            controller.open(review, row);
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
