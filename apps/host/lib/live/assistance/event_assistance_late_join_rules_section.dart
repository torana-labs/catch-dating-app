import 'package:catch_host_app/live/widgets/host_day_time_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_rules.dart';
import 'package:catch_live/domain/event_assistance_late_join_setup.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The shortest time between two messages to one guest, in minutes.
const _messageWaits = [
  0,
  5,
  10,
  15,
  20,
  30,
  45,
  60,
  90,
  120,
  180,
  240,
  360,
  720,
  1440,
];

enum _RuleField { messages }

/// How long guests can join, how many messages they get and what happens when
/// they don't answer.
class EventAssistanceLateJoinRulesSection extends StatelessWidget {
  const EventAssistanceLateJoinRulesSection({
    super.key,
    required this.rules,
    required this.setup,
    required this.serverTime,
    required this.onChanged,
  });
  final AssistanceLateJoinRules rules;
  final LateJoinSettingSetup setup;
  final int serverTime;
  final ValueChanged<AssistanceLateJoinRules> onChanged;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final running = setup.eventEnd > serverTime;
    return CatchFormScope(
      limits: {
        _RuleField.messages: CatchContractConstraints
            .eventAssistanceLateJoinInputPolicyMaxMessagesPerEpisode
            .limits,
      },
      child: CatchSection(
        footer: CatchText(
          '${l10n.eventAssistanceLateJoinMaximumBody} '
          '${l10n.eventAssistanceLateJoinGapBody}',
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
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
            onChanged: (custom) => onChanged(
              rules.copyWith(
                // A time of their own starts at the end of the event.
                cutoff: custom!
                    ? LateJoinAtTime(setup.eventEnd)
                    : const LateJoinEventEnd(),
              ),
            ),
          ),
          if (rules.cutoff case LateJoinAtTime(:final at))
            HostDayTimeField.running(
              key: const ValueKey('lateJoin.cutoff'),
              label: l10n.eventAssistanceLateJoinCutoff,
              at: at,
              from: serverTime,
              until: setup.eventEnd,
              opensOn: at,
              onChanged: (at) =>
                  onChanged(rules.copyWith(cutoff: LateJoinAtTime(at!))),
            ),
          CatchStepperField(
            key: const ValueKey('lateJoin.maximum'),
            title: l10n.eventAssistanceLateJoinMaximum,
            field: _RuleField.messages,
            value: rules.maxMessagesPerEpisode,
            onChanged: (v) =>
                onChanged(rules.copyWith(maxMessagesPerEpisode: v)),
          ),
          CatchDurationField(
            key: const ValueKey('lateJoin.gap'),
            label: l10n.eventAssistanceLateJoinGap,
            minutes: rules.minimumMinutesBetweenMessages,
            steps: _messageWaits,
            onChanged: (minutes) => onChanged(
              rules.copyWith(minimumMinutesBetweenMessages: minutes),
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
            onChanged: (picked) =>
                onChanged(rules.copyWith(unanswered: picked)),
          ),
        ],
      ),
    );
  }
}
