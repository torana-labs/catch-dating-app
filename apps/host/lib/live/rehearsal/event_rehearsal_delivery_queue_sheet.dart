import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_section.dart'
    show EventAssistanceDeliveryQueueSection;
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_delivery_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_deliveries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_reviews.dart';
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
    return EventAssistanceQueueSheet<RehearsalAssistanceReview>(
      title: context.l10n.eventAssistanceDeliveryTitle,
      subtitle: context.l10n.eventAssistanceDeliveryBody,
      pending: [
        for (final scope in pending)
          CatchTaskRow(
            key: ValueKey('delivery.pending.${scope.messageId}'),
            title: context.l10n.eventAssistanceDeliveryPending,
            support: context.l10n.eventAssistanceDeliveryPendingBody,
            tone: CatchIndexRowTone.warning,
            onTap: () => review(scope),
          ),
      ],
      value: ref.watch(provider),
      onReload: () => ref.read(provider.notifier).reload(),
      builder: (context, session) {
        final queue = session.snapshot.deliveryReviews;
        if (queue == null) {
          return CatchText(
            context.l10n.eventAssistanceDeliveryMissing,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
        }
        return EventAssistanceDeliveryQueueSection(
          items: queue.deliveries.map((r) => r.evidence).toList(),
          actorUid: session.account.uid,
          note: context.l10n.eventAssistanceDeliveryPracticeBody,
          onReview: (id) => review(
            queue.deliveries.singleWhere((r) => r.scope.messageId == id).scope,
          ),
        );
      },
    );
  }
}
