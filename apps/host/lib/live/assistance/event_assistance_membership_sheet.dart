import 'package:catch_host_app/live/assistance/event_assistance_membership_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Live transport adapter; the original per-guest owner survives a sheet refresh.
class EventAssistanceMembershipSheet extends ConsumerWidget {
  const EventAssistanceMembershipSheet({
    super.key,
    required this.scope,
    required this.guestName,
  });
  final EventAssistanceGuestScope scope;
  final String guestName;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = eventAssistanceMembershipProvider(scope);
    final page = ref.watch(query);
    final owner = eventAssistanceMembershipControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = switch (state) {
      final MembershipForm form => form,
      _ => null,
    };
    void reload() {
      if (form != null) {
        controller.reload();
      } else {
        ref.read(query.notifier).reload();
      }
    }

    return EventAssistanceReviewSheet<EventAssistanceMembershipSession>(
      title: guestName,
      unavailableTitle: context.l10n.eventAssistanceGroupReview,
      value: form == null ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: switch (state) {
        MembershipUnavailable(:final error) => error,
        MembershipIdle() || MembershipForm() => null,
      },
      onReload: () => ref.read(query.notifier).reload(),
      builder: (context, review, run, failure) => EventAssistanceMembershipForm(
        key: ObjectKey(review),
        guestName: guestName,
        facts: (form?.result?.view ?? review.view).facts,
        actorUid: review.account.uid,
        handoverReview: review.view.handoverReview,
        phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
          review.isCurrent,
        ),
        submittedDecision: form?.change?.decision,
        error: form?.error ?? failure,
        onDecide: (choice) => run(() {
          controller.open(review);
          controller.select(choice);
          return controller.submit();
        }),
        onRetry: () => run(controller.retry),
        onReload: reload,
        onDone: () => Navigator.of(context).pop(),
      ),
    );
  }
}
