import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceDeliveryEntrySection extends StatelessWidget {
  const EventAssistanceDeliveryEntrySection({
    super.key,
    required this.onReview,
    this.confirmationNeeded = false,
  });
  final VoidCallback onReview;
  final bool confirmationNeeded;
  @override
  Widget build(BuildContext context) => CatchSection(
    children: [
      CatchIndexRow(
        title: context.l10n.eventAssistanceDeliveryTitle,
        body: confirmationNeeded
            ? context.l10n.eventAssistanceDeliveryPendingBody
            : context.l10n.eventAssistanceDeliveryBody,
        badge: confirmationNeeded
            ? CatchIndexRowBadge(
                label: context.l10n.eventAssistanceDeliveryPending,
                tone: CatchBadgeTone.warning,
              )
            : null,
        density: CatchIndexRowSize.regular,
        end: const CatchRowEnd.opens(),
        onTap: onReview,
      ),
    ],
  );
}
