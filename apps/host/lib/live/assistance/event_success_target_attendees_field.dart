import 'package:catch_host_app/live/assistance/widgets/event_run_settings_editor.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// How many guests the plan is made for.
class EventSuccessTargetAttendeesField extends StatelessWidget {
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
    return EventRunNumberRow(
      title: l10n.eventSuccessEventSuccessHostSetupTextTargetAttendees,
      support: l10n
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
