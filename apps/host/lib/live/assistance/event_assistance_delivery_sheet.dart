import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceDeliverySheet extends ConsumerWidget {
  const EventAssistanceDeliverySheet({
    super.key,
    required this.scope,
    required this.query,
  });
  final EventAssistanceDeliveryScope scope;
  final EventAssistanceDeliveryQuery query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageProvider = eventAssistanceDeliveriesProvider(query);
    final page = ref.watch(pageProvider);
    final pageState = catchAsyncStateFromAsyncValue(page);
    final owner = eventAssistanceDeliveryControllerProvider(scope);
    final state = ref.watch(owner);
    final controller = ref.read(owner.notifier);
    final form = state is AssistanceDeliveryForm ? state : null;
    final privateReadDenied =
        pageState.error is PermissionException ||
        pageState.error is SignInRequiredException;
    void reload() {
      if (form?.canReload ?? false) controller.reload();
      ref.read(pageProvider.notifier).reload();
    }

    return EventAssistanceReviewSheet<EventAssistanceDeliveriesSession>(
      title: context.l10n.eventAssistanceDeliveryTitle,
      value: form == null || privateReadDenied
          ? page
          : AsyncData(form.review.session),
      canDismiss: state.canDismiss,
      unavailable: state is AssistanceDeliveryUnavailable ? state.error : null,
      onReload: reload,
      builder: (context, session, run, failure) {
        final newer = pageState.isSettledData
            ? pageState.value?.page.deliveries
                  .where((r) => r.scope == scope)
                  .firstOrNull
            : null;
        final original = form?.result?.view ?? form?.review.delivery;
        final row =
            newer != null &&
                (original == null ||
                    newer.observedAt >= original.observedAt &&
                        newer.revision >= original.revision)
            ? newer
            : original ??
                  session.page.deliveries
                      .where((r) => r.scope == scope)
                      .firstOrNull;
        if (row == null) {
          return EventAssistanceMissingSheet(
            title: context.l10n.eventAssistanceDeliveryTitle,
            message: context.l10n.eventAssistanceDeliveryMissing,
            onReload: reload,
          );
        }
        return EventAssistanceDeliveryForm(
          item: row.evidence,
          actorUid: session.account.uid,
          phase: (form?.phase ?? EventAssistancePhase.ready).whenCurrent(
            session.isCurrent,
          ),
          error: form?.error ?? failure,
          onTakeOver: row is! AssistanceActionableDelivery
              ? null
              : () => run(() {
                  controller.open(session.review(row));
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
