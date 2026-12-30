import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A bounded list of message evidence, shared by live and practice adapters.
class EventAssistanceDeliveryQueueSection extends StatelessWidget {
  const EventAssistanceDeliveryQueueSection({
    super.key,
    required this.items,
    required this.actorUid,
    required this.onReview,
    required this.onReload,
    this.onPrevious,
    this.onNext,
    this.practice = false,
  });
  final List<AssistanceDeliveryEvidence> items;
  final String actorUid;
  final ValueChanged<String> onReview;
  final VoidCallback onReload;
  final VoidCallback? onPrevious, onNext;
  final bool practice;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchText(
          l10n.eventAssistanceDeliveryBody,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchSection(
          whenEmpty: CatchEmptyReason.allClear(
            title: l10n.emptyMessagesWaitingTitle,
          ),
          children: [
            for (final row in items)
              CatchIndexRow(
                key: ValueKey('delivery.message.${row.messageId}'),
                icon: CatchIcons.chat,
                title:
                    row.displayName ?? l10n.eventAssistanceDeliveryUnknownGuest,
                end: CatchRowEnd.value(deliveryStatusLabel(l10n, row.status)),
                subtitle: deliveryPurposeLabel(l10n, row.purpose),
                body: deliveryHandlingLabel(l10n, row.handling, actorUid),
                meta: deliveryTimeLabel(context, row.createdAt),
                onTap: () => onReview(row.messageId),
              ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            if (practice || items.isNotEmpty)
              CatchText(
                practice
                    ? l10n.eventAssistanceDeliveryPracticeBody
                    : l10n.eventAssistanceDeliveryPageBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                if (onPrevious != null)
                  CatchButton(
                    label: l10n.eventAssistanceDeliveryPrevious,
                    variant: CatchButtonVariant.secondary,
                    onPressed: onPrevious,
                  ),
                if (onNext != null)
                  CatchButton(
                    label: l10n.eventAssistanceDeliveryNext,
                    variant: CatchButtonVariant.secondary,
                    onPressed: onNext,
                  ),
                CatchButton(
                  label: l10n.eventAssistanceDeliveryReload,
                  variant: CatchButtonVariant.quiet,
                  onPressed: onReload,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
