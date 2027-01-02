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
      if (confirmationNeeded)
        CatchTaskRow(
          title: context.l10n.eventAssistanceDeliveryTitle,
          support: context.l10n.eventAssistanceDeliveryPendingBody,
          tone: CatchIndexRowTone.warning,
          onTap: onReview,
        )
      else
        CatchLinkRow(
          title: context.l10n.eventAssistanceDeliveryTitle,
          support: context.l10n.eventAssistanceDeliveryBody,
          onTap: onReview,
        ),
    ],
  );
}
