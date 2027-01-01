import 'package:catch_host_app/live/assistance/event_assistance_delivery_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_delivery_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_reviews.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalDeliverySheet extends ConsumerWidget {
  const EventRehearsalDeliverySheet({
    super.key,
    required this.scope,
    this.practiceOperatorId,
  });
  final RehearsalDeliveryScope scope;
  final String? practiceOperatorId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventRehearsalAssistanceProvider(
      scope.sessionId,
      practiceOperatorId: practiceOperatorId,
    );
    final page = ref.watch(pageProvider);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventRehearsalDeliveryControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is RehearsalDeliveryForm ? state : null;
    final privateReadDenied =
        pageState.error is PermissionException ||
        pageState.error is SignInRequiredException;
    void reload() {
      if (form?.canReload ?? false) controller.reload();
      ref.read(pageProvider.notifier).reload();
    }

    return EventAssistanceReviewSheet<RehearsalAssistanceReview>(
      title: context.l10n.eventAssistanceDeliveryTitle,
      value: form == null || privateReadDenied ? page : AsyncData(form.review),
      canDismiss: state.canDismiss,
      unavailable: state is RehearsalDeliveryUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, review, run, failure) {
        final l10n = context.l10n;
        final snapshot = form?.result ?? review.snapshot;
        final confirmed = snapshot.deliveryReviews?.deliveries
            .where((r) => r.scope == scope)
            .firstOrNull;
        final newer = pageState.isSettledData
            ? pageState.value?.snapshot.deliveryReviews?.deliveries
                  .where((r) => r.scope == scope)
                  .firstOrNull
            : null;
        final original = confirmed ?? form?.delivery;
        final row =
            newer != null &&
                (original == null ||
                    newer.evidence.observedAt >= original.evidence.observedAt &&
                        newer.evidence.revision >= original.evidence.revision)
            ? newer
            : form?.result != null && confirmed == null
            ? null
            : original;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: l10n.eventAssistanceDeliveryTitle,
            message: form?.result == null
                ? l10n.eventAssistanceDeliveryMissing
                : '${l10n.eventAssistanceDeliverySaved}. '
                      '${l10n.eventAssistanceDeliveryMissing}',
            onReload: reload,
          );
        }
        final manager = review.snapshot.staffReview?.isManager != false;
        return EventAssistanceDeliveryForm(
          item: row.evidence,
          practice: true,
          actorUid: review.account.uid,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            review.isCurrent,
          ),
          readOnly: manager ? null : l10n.eventAssistanceDeliveryPracticeHost,
          error: form?.error ?? failure,
          onTakeOver: row is! RehearsalActionableDelivery || !manager
              ? null
              : () => run(() {
                  controller.open(review, row);
                  return controller.takeOver();
                }),
          onRetry: () => run(controller.retry),
          onReload: reload,
          onDone: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
