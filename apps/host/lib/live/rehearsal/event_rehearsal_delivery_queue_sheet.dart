import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_section.dart'
    show EventAssistanceDeliveryQueueSection;
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_delivery_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_deliveries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_reviews.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalDeliveryQueueSheet extends ConsumerStatefulWidget {
  const EventRehearsalDeliveryQueueSheet({
    super.key,
    required this.sessionId,
    this.practiceOperatorId,
  });
  final String sessionId;
  final String? practiceOperatorId;
  @override
  ConsumerState<EventRehearsalDeliveryQueueSheet> createState() =>
      _EventRehearsalDeliveryQueueSheetState();
}

class _EventRehearsalDeliveryQueueSheetState
    extends ConsumerState<EventRehearsalDeliveryQueueSheet> {
  @override
  Widget build(BuildContext context) {
    final provider = eventRehearsalAssistanceProvider(
      widget.sessionId,
      practiceOperatorId: widget.practiceOperatorId,
    );
    final pending = ref
        .watch(eventRehearsalPendingDeliveriesProvider)
        .where((s) => s.sessionId == widget.sessionId);
    void review(RehearsalDeliveryScope scope) => showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventRehearsalDeliverySheet(
        scope: scope,
        practiceOperatorId: widget.practiceOperatorId,
      ),
    );
    return CatchSheet.standard(
      title: context.l10n.eventAssistanceDeliveryTitle,
      badge: context.l10n.hostEventRehearsalBadge,
      badgeTone: CatchBadgeTone.danger,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (CatchFilled.of([...pending]) case final pending?) ...[
            CatchSection(
              children: [
                for (final scope in pending)
                  CatchIndexRow(
                    key: ValueKey('delivery.pending.${scope.messageId}'),
                    icon: CatchIcons.refresh,
                    title: context.l10n.eventAssistanceDeliveryPending,
                    subtitle: context.l10n.eventAssistanceDeliveryPendingBody,
                    end: const CatchRowEnd.opens(),
                    onTap: () => review(scope),
                  ),
              ],
            ),
            const SizedBox(height: CatchGaps.section),
          ],
          CatchAsyncBoundary<RehearsalAssistanceReview>(
            value: ref.watch(provider),
            initialLoadTimeout: null,
            onRetry: () => ref.read(provider.notifier).reload(),
            loadingBuilder: (_) => const CatchSection.loading(rows: 3),
            errorBuilder: (_, error, _, retry) => CatchLocalizedErrorState(
              error,
              title: context.l10n.loadFailedMessages,
              onRetry: retry,
            ),
            builder: (_, session) {
              final queue = session.snapshot.deliveryReviews;
              if (queue == null) {
                return CatchSection.failed(
                  message: context.l10n.eventAssistanceDeliveryMissing,
                  retryLabel: context.l10n.eventAssistanceDeliveryReload,
                  onRetry: () => ref.read(provider.notifier).reload(),
                );
              }
              return EventAssistanceDeliveryQueueSection(
                items: queue.deliveries.map((r) => r.evidence).toList(),
                actorUid: session.account.uid,
                practice: true,
                onReview: (id) => review(
                  queue.deliveries
                      .singleWhere((r) => r.scope.messageId == id)
                      .scope,
                ),
                onReload: () => ref.read(provider.notifier).reload(),
              );
            },
          ),
        ],
      ),
    );
  }
}
