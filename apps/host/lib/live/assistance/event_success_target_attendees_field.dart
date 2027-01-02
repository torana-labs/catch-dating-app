import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _TargetField { guests }

final _limits = <Object, CatchFieldLimits>{
  _TargetField.guests: CatchContractConstraints
      .saveEventSuccessPlanSetupCallablePayloadSetupTargetAttendeeCount
      .limits,
};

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
    return CatchFormScope(
      limits: _limits,
      child: CatchStepperField(
        field: _TargetField.guests,
        title: title,
        decreaseSemanticLabel: l10n.hostRunFewer(setting: title),
        increaseSemanticLabel: l10n.hostRunMore(setting: title),
        help: l10n
            .eventSuccessEventSuccessHostSetupTextRecommendedRangeRecommendedminRecommendedmax(
              recommendedMin: recommendedMin,
              recommendedMax: recommendedMax,
            ),
        value: value,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}
