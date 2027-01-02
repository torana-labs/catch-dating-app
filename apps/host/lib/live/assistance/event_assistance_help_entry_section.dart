import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceHelpEntrySection extends StatelessWidget {
  const EventAssistanceHelpEntrySection({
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
          title: context.l10n.eventAssistanceHelpTitle,
          support: context.l10n.eventAssistanceHelpPendingBody,
          tone: CatchIndexRowTone.warning,
          onTap: onReview,
        )
      else
        CatchLinkRow(
          title: context.l10n.eventAssistanceHelpTitle,
          support: context.l10n.eventAssistanceHelpBody,
          onTap: onReview,
        ),
    ],
  );
}
