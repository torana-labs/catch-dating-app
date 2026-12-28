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
      CatchIndexRow(
        title: context.l10n.eventAssistanceHelpTitle,
        body: confirmationNeeded
            ? context.l10n.eventAssistanceHelpPendingBody
            : context.l10n.eventAssistanceHelpBody,
        badge: confirmationNeeded
            ? CatchIndexRowBadge(
                label: context.l10n.eventAssistanceHelpPending,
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
