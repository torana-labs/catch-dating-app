import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ways an event of the host's own kind can run, simplest first. The
/// host-led program is left out: it runs exactly like the open format.
const createRunStyles = <EventInteractionModel>[
  EventInteractionModel.openFormat,
  EventInteractionModel.teamRotations,
  EventInteractionModel.pairedRotations,
  EventInteractionModel.seatedTable,
  EventInteractionModel.freeFormMixer,
  EventInteractionModel.pacePods,
  EventInteractionModel.routeStops,
];

/// An event of the host's own kind: what they call it, how it runs, and what
/// they record each round. Results need groups to record them for, so the
/// last choice shows only when the event makes groups.
class CreateKindSection extends StatelessWidget {
  const CreateKindSection({
    super.key,
    required this.draft,
    required this.enabled,
    required this.onName,
    required this.onRunStyle,
    required this.onResult,
  });

  final EventDraft draft;
  final bool enabled;
  final ValueChanged<String> onName;
  final ValueChanged<EventInteractionModel>? onRunStyle;
  final ValueChanged<EventSuccessUnitOutcome>? onResult;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format = createFormatOf(draft)!;
    final profile = EventSuccessActivityProfile.forFormat(format);
    final style =
        format.interactionModel == EventInteractionModel.hostLedProgram
        ? EventInteractionModel.openFormat
        : format.interactionModel;
    final onRunStyle = enabled ? this.onRunStyle : null;
    final onResult = enabled ? this.onResult : null;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        CatchTextField(
          key: const ValueKey<String>('create-kind-name'),
          field: CreateField.kindName,
          label: l10n.hostCreateKindName,
          help: l10n.hostCreateKindNameHelp,
          optional: true,
          value: draft.customActivityLabel ?? '',
          onChanged: enabled ? onName : null,
        ),
        CatchChoiceField<EventInteractionModel>(
          key: const ValueKey<String>('create-run-style'),
          label: l10n.hostCreateRunStyle,
          value: style,
          options: [
            for (final option in createRunStyles)
              CatchSelectionMenuItem(
                value: option,
                label: l10n.hostCreateRunStyleLabel(style: option.name),
                sublabel: l10n.hostCreateRunStyleNote(style: option.name),
              ),
          ],
          onChanged: onRunStyle == null
              ? null
              : (option) {
                  if (option != null) onRunStyle(option);
                },
          help: l10n.hostCreateRunStyleNote(style: style.name),
        ),
        if (profile.assignmentResolution.supported)
          CatchChoiceField<EventSuccessUnitOutcome>(
            key: const ValueKey<String>('create-result'),
            label: l10n.hostCreateResult,
            value: profile.unitOutcome,
            options: [
              for (final option in EventSuccessUnitOutcome.values)
                CatchSelectionMenuItem(
                  value: option,
                  label: l10n.hostCreateResultLabel(result: option.name),
                  sublabel: l10n.hostCreateResultNote(result: option.name),
                ),
            ],
            onChanged: onResult == null
                ? null
                : (option) {
                    if (option != null) onResult(option);
                  },
            help: l10n.hostCreateResultNote(result: profile.unitOutcome.name),
          ),
      ],
    );
  }
}
