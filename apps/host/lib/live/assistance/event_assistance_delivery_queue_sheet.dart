import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_deliveries.dart';
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceDeliveryQueueSheet extends ConsumerStatefulWidget {
  const EventAssistanceDeliveryQueueSheet({
    super.key,
    required this.organizerId,
    required this.eventId,
  });
  final String organizerId, eventId;
  @override
  ConsumerState<EventAssistanceDeliveryQueueSheet> createState() =>
      _EventAssistanceDeliveryQueueSheetState();
}

class _EventAssistanceDeliveryQueueSheetState
    extends ConsumerState<EventAssistanceDeliveryQueueSheet> {
  final _cursors = <String?>[null];
  @override
  Widget build(BuildContext context) {
    final query = EventAssistanceDeliveryQuery(
      organizerId: widget.organizerId,
      eventId: widget.eventId,
      cursor: _cursors.last,
    );
    final provider = eventAssistanceDeliveriesProvider(query);
    final pending = ref
        .watch(eventAssistancePendingDeliveriesProvider)
        .where(
          (s) =>
              s.organizerId == widget.organizerId &&
              s.eventId == widget.eventId,
        );
    void review(EventAssistanceDeliveryScope scope) =>
        showCatchBottomSheet<void>(
          context: context,
          builder: (_) =>
              EventAssistanceDeliverySheet(scope: scope, query: query),
        );
    return EventAssistanceQueueSheet<EventAssistanceDeliveriesSession>(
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
      builder: (_, session) => EventAssistanceDeliveryQueueSection(
        items: session.page.deliveries.map((row) => row.evidence).toList(),
        actorUid: session.account.uid,
        onReview: (id) => review(query.scopeFor(id)),
        onPrevious: _cursors.length < 2
            ? null
            : () {
                if (_cursors.last != query.cursor) return;
                setState(() => _cursors.removeLast());
              },
        onNext: session.page.nextCursor == null
            ? null
            : () {
                if (_cursors.last != query.cursor) return;
                setState(() => _cursors.add(session.page.nextCursor));
              },
      ),
    );
  }
}
