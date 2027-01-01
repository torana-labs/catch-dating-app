import 'package:catch_host_app/live/assistance/event_assistance_late_join_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_rules.dart';
import 'package:catch_live/domain/event_assistance_late_join_setup.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How long guests can join, how many messages they get and what happens when
/// they don't answer.
class EventAssistanceLateJoinRulesSection extends StatelessWidget {
  const EventAssistanceLateJoinRulesSection({
    super.key,
    required this.rules,
    required this.setup,
    required this.serverTime,
    required this.onChanged,
    required this.onChooseCutoff,
  });
  final AssistanceLateJoinRules rules;
  final LateJoinSettingSetup setup;
  final int serverTime;
  final ValueChanged<AssistanceLateJoinRules> onChanged;
  final VoidCallback onChooseCutoff;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final running = setup.eventEnd > serverTime;
    return CatchSection(
      children: [
        CatchChoiceField<bool>(
          key: const ValueKey('lateJoin.window'),
          label: l10n.eventAssistanceLateJoinWindow,
          value: rules.cutoff is LateJoinAtTime,
          options: [
            CatchSelectionMenuItem(
              value: false,
              label: l10n.eventAssistanceLateJoinEventEnd,
            ),
            CatchSelectionMenuItem(
              value: true,
              label: l10n.eventAssistanceLateJoinCustomTime,
              enabled: running,
            ),
          ],
          onChanged: (custom) => custom!
              ? onChooseCutoff()
              : onChanged(rules.copyWith(cutoff: const LateJoinEventEnd())),
        ),
        if (rules.cutoff case LateJoinAtTime(:final at))
          CatchPickerField(
            key: const ValueKey('lateJoin.cutoff'),
            label: l10n.eventAssistanceLateJoinCutoff,
            text: lateJoinTimeLabel(at),
            icon: CatchIcons.time,
            onOpen: running ? onChooseCutoff : null,
          ),
        CatchField.stepper(
          copy: catchFieldCopy(l10n),
          key: const ValueKey('lateJoin.maximum'),
          title: l10n.eventAssistanceLateJoinMaximum,
          body: l10n.eventAssistanceLateJoinMaximumBody,
          contract: CatchContractConstraints
              .eventAssistanceLateJoinInputPolicyMaxMessagesPerEpisode,
          value: rules.maxMessagesPerEpisode,
          min: 0,
          max: 100,
          decreaseSemanticLabel: l10n.eventAssistanceLateJoinDecrease,
          increaseSemanticLabel: l10n.eventAssistanceLateJoinIncrease,
          onChanged: (v) =>
              onChanged(rules.copyWith(maxMessagesPerEpisode: v.toInt())),
        ),
        CatchField.stepper(
          copy: catchFieldCopy(l10n),
          key: const ValueKey('lateJoin.gap'),
          title: l10n.eventAssistanceLateJoinGap,
          body: l10n.eventAssistanceLateJoinGapBody,
          contract: CatchContractConstraints
              .eventAssistanceLateJoinInputPolicyMinimumMinutesBetweenMessages,
          value: rules.minimumMinutesBetweenMessages,
          min: 0,
          max: 1440,
          decreaseSemanticLabel: l10n.eventAssistanceLateJoinDecrease,
          increaseSemanticLabel: l10n.eventAssistanceLateJoinIncrease,
          onChanged: (v) => onChanged(
            rules.copyWith(minimumMinutesBetweenMessages: v.toInt()),
          ),
        ),
        CatchChoiceField<LateJoinUnansweredRule>(
          key: const ValueKey('lateJoin.unanswered'),
          label: l10n.eventAssistanceLateJoinUnanswered,
          help: l10n.eventAssistanceLateJoinUnansweredBody,
          value: rules.unanswered,
          options: [
            for (final v in LateJoinUnansweredRule.values)
              CatchSelectionMenuItem(
                value: v,
                label: switch (v) {
                  LateJoinUnansweredRule.keepUnknownUntilCutoff =>
                    l10n.eventAssistanceLateJoinKeepUnknown,
                  LateJoinUnansweredRule.hostReviewAtDeadline =>
                    l10n.eventAssistanceLateJoinHostReview,
                },
              ),
          ],
          onChanged: (picked) => onChanged(rules.copyWith(unanswered: picked)),
        ),
      ],
    );
  }
}
