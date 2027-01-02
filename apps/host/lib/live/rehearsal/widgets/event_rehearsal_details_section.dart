import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum EventRehearsalDetail { title, venue, goal, prompt }

/// What a practice event is called, where it is, how long it runs and what the
/// host wants from it. None of it may be left empty.
class EventRehearsalDetailsSection extends StatelessWidget {
  const EventRehearsalDetailsSection({
    super.key,
    required this.texts,
    required this.minutes,
    required this.onText,
    required this.onMinutes,
    required this.checked,
  });

  /// The lengths to pick from; the server takes 30 minutes to 6 hours.
  static const _steps = [30, 45, 60, 75, 90, 120, 150, 180, 240, 300, 360];

  static bool validMinutes(int minutes) => minutes >= 30 && minutes <= 360;

  final Map<EventRehearsalDetail, String> texts;
  final int minutes;
  final void Function(EventRehearsalDetail detail, String text) onText;
  final ValueChanged<int> onMinutes;

  /// Shows what is missing, once the host tried to save.
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String? missing(EventRehearsalDetail detail, String label) =>
        checked && texts[detail]!.trim().isEmpty
        ? l10n.coreCatchFormValidationRequired(field: label)
        : null;
    return CatchFormScope(
      limits: {
        EventRehearsalDetail.title: CatchContractConstraints
            .updateEventRehearsalSetupCallablePayloadSetupTitle
            .limits,
        EventRehearsalDetail.venue: CatchContractConstraints
            .updateEventRehearsalSetupCallablePayloadSetupLocationName
            .limits,
        EventRehearsalDetail.goal: CatchContractConstraints
            .updateEventRehearsalSetupCallablePayloadSetupHostGoal
            .limits,
        EventRehearsalDetail.prompt: CatchContractConstraints
            .updateEventRehearsalSetupCallablePayloadSetupAttendeePrompt
            .limits,
      },
      child: CatchSection(
        title: l10n.hostRehearsalEventDetails,
        children: [
          CatchTextField(
            key: const ValueKey('practice.details.title'),
            field: EventRehearsalDetail.title,
            label: l10n.hostRehearsalEventTitle,
            value: texts[EventRehearsalDetail.title]!,
            error: missing(
              EventRehearsalDetail.title,
              l10n.hostRehearsalEventTitle,
            ),
            onChanged: (text) => onText(EventRehearsalDetail.title, text),
          ),
          CatchTextField(
            key: const ValueKey('practice.details.venue'),
            field: EventRehearsalDetail.venue,
            label: l10n.hostRehearsalVenue,
            mode: CatchTextFieldMode.name,
            value: texts[EventRehearsalDetail.venue]!,
            error: missing(EventRehearsalDetail.venue, l10n.hostRehearsalVenue),
            onChanged: (text) => onText(EventRehearsalDetail.venue, text),
          ),
          CatchDurationField(
            key: const ValueKey('practice.details.length'),
            label: l10n.hostEventRehearsalDuration,
            minutes: minutes,
            steps: _steps,
            error: validMinutes(minutes)
                ? null
                : l10n.hostRehearsalDurationRange,
            onChanged: (minutes) => onMinutes(minutes!),
          ),
          CatchTextField.paragraph(
            key: const ValueKey('practice.details.goal'),
            field: EventRehearsalDetail.goal,
            label: l10n.hostRehearsalHostGoal,
            lines: 2,
            value: texts[EventRehearsalDetail.goal]!,
            error: missing(
              EventRehearsalDetail.goal,
              l10n.hostRehearsalHostGoal,
            ),
            onChanged: (text) => onText(EventRehearsalDetail.goal, text),
          ),
          CatchTextField.paragraph(
            key: const ValueKey('practice.details.prompt'),
            field: EventRehearsalDetail.prompt,
            label: l10n.hostRehearsalGuestPrompt,
            lines: 2,
            value: texts[EventRehearsalDetail.prompt]!,
            error: missing(
              EventRehearsalDetail.prompt,
              l10n.hostRehearsalGuestPrompt,
            ),
            onChanged: (text) => onText(EventRehearsalDetail.prompt, text),
          ),
        ],
      ),
    );
  }
}
