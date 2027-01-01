import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One page of messages to guests, and whether each arrived.
class EventAssistanceDeliveryQueueSection extends StatelessWidget {
  const EventAssistanceDeliveryQueueSection({
    super.key,
    required this.items,
    required this.actorUid,
    required this.onReview,
    this.onPrevious,
    this.onNext,
    this.note,
  });
  final List<AssistanceDeliveryEvidence> items;
  final String actorUid;
  final ValueChanged<String> onReview;
  final VoidCallback? onPrevious, onNext;
  final String? note;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      note: note,
      empty: l10n.eventAssistanceDeliveryEmpty,
      footer: onPrevious == null && onNext == null
          ? null
          : EventAssistancePagerSection(
              previousLabel: l10n.eventAssistanceDeliveryPrevious,
              nextLabel: l10n.eventAssistanceDeliveryNext,
              onPrevious: onPrevious,
              onNext: onNext,
            ),
      children: [
        for (final row in items)
          CatchPersonRow(
            key: ValueKey('delivery.message.${row.messageId}'),
            name: row.displayName,
            support: _about(l10n, row),
            badge: CatchIndexRowBadge(
              label: deliveryStatusLabel(l10n, row.status),
              tone: switch (row.status) {
                AssistanceDeliveryStatus.delivered ||
                AssistanceDeliveryStatus.read => CatchBadgeTone.success,
                AssistanceDeliveryStatus.failed => CatchBadgeTone.danger,
                AssistanceDeliveryStatus.unknown ||
                AssistanceDeliveryStatus.conflictingEvidence ||
                AssistanceDeliveryStatus.notDispatched ||
                AssistanceDeliveryStatus.revoked => CatchBadgeTone.warning,
                AssistanceDeliveryStatus.notSubmitted ||
                AssistanceDeliveryStatus.reserved ||
                AssistanceDeliveryStatus.accepted => CatchBadgeTone.neutral,
              },
            ),
            onTap: () => onReview(row.messageId),
          ),
      ],
    );
  }

  /// Two lines at most: which message and when, then who is on it.
  String _about(AppLocalizations l10n, AssistanceDeliveryEvidence row) {
    final message =
        '${deliveryPurposeLabel(l10n, row.purpose)} · '
        '${deliveryTimeLabel(row.createdAt)}';
    return row.displayName == null
        ? '${l10n.eventAssistanceDeliveryUnknownGuest}\n$message'
        : '$message\n${deliveryHandlingLabel(l10n, row.handling, actorUid)}';
  }
}
