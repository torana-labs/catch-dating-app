import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_deliveries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    final start = _cursors.last;
    // A page with more behind it is always full, so an empty one is the end.
    final query = EventAssistanceDeliveryQuery(
      organizerId: widget.organizerId,
      eventId: widget.eventId,
      cursor: start,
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
    return CatchSheet.standard(
      title: context.l10n.eventAssistanceDeliveryTitle,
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
          CatchAsyncBoundary<EventAssistanceDeliveriesSession>(
            value: ref.watch(provider),
            initialLoadTimeout: null,
            onRetry: () => ref.read(provider.notifier).reload(),
            loadingBuilder: (_) => const CatchSection.loading(rows: 3),
            errorBuilder: (_, error, _, retry) => CatchLocalizedErrorState(
              error,
              title: context.l10n.loadFailedMessages,
              onRetry: retry,
              actions: [
                if (_cursors.length > 1)
                  CatchButton(
                    label: context.l10n.eventAssistanceDeliveryPrevious,
                    variant: CatchButtonVariant.quiet,
                    onPressed: () => setState(() => _cursors.removeLast()),
                  ),
              ],
            ),
            builder: (_, session) => EventAssistanceDeliveryQueueSection(
              items: session.page.deliveries
                  .map((row) => row.evidence)
                  .toList(),
              actorUid: session.account.uid,
              onReview: (id) => review(query.scopeFor(id)),
              onReload: () => ref.read(provider.notifier).reload(),
              onPrevious: _cursors.length < 2
                  ? null
                  : () {
                      if (_cursors.last != start) {
                        return;
                      }
                      setState(() => _cursors.removeLast());
                    },
              onNext: session.page.nextCursor == null
                  ? null
                  : () {
                      if (_cursors.last != start) {
                        return;
                      }
                      setState(() => _cursors.add(session.page.nextCursor));
                    },
            ),
          ),
        ],
      ),
    );
  }
}
