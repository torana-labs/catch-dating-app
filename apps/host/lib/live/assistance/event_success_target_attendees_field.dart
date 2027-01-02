import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How many guests the plan is made for.
class EventSuccessTargetAttendeesField extends StatelessWidget
    with CatchOutlinedField {
  const EventSuccessTargetAttendeesField({
    super.key,
    required this.value,
    required this.recommendedMin,
    required this.recommendedMax,
    required this.enabled,
    required this.onChanged,
  });

  final int value;
  final int recommendedMin;
  final int recommendedMax;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = l10n.eventSuccessEventSuccessHostSetupTextTargetAttendees;
    return CatchStepperField(
      // No contract: the plan is made for a number, and nothing limits it.
      title: title,
      decreaseSemanticLabel: l10n.hostRunFewer(setting: title),
      increaseSemanticLabel: l10n.hostRunMore(setting: title),
      help: l10n
          .eventSuccessEventSuccessHostSetupTextRecommendedRangeRecommendedminRecommendedmax(
            recommendedMin: recommendedMin,
            recommendedMax: recommendedMax,
          ),
      value: value,
      min: 1,
      max: 1000,
      onChanged: enabled ? onChanged : null,
    );
  }
}
