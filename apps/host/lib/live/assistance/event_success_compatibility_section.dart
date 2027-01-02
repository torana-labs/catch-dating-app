import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessCompatibilitySection extends StatelessWidget {
  const EventSuccessCompatibilitySection({super.key, required this.plan});

  final EventSuccessPlan plan;

  @override
  Widget build(BuildContext context) {
    final rankingOn = plan.compatibilityAffectsRanking;
    final pack = plan.questionnaireConfig.pack;
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.eventSuccessEventSuccessHostSharedTextMatchClueQuestions,
      footer: CatchText(
        rankingOn
            ? l10n.eventSuccessEventSuccessHostSharedTextSuggestedPairingsCanUse
            : l10n.eventSuccessEventSuccessHostSharedTextAnswersCanStillShape,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      children: [
        CatchFactRow(
          label: pack.title,
          value: rankingOn
              ? l10n.eventSuccessEventSuccessHostSharedLabelCanGuidePairings
              : l10n.eventSuccessEventSuccessHostSharedLabelCluesOnly,
        ),
      ],
    );
  }
}
