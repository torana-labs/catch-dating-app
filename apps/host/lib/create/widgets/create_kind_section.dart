import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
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
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('create-kind-name'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostCreateKindName,
            helperText: l10n.hostCreateKindNameHelp,
            contract: CatchContractConstraints
                .updatePrivateEventDetailsCallablePayloadDetailsEventFormatValueCustomActivityLabel,
            labelMode: CatchFieldLabelTextMode.optional,
            initialValue: draft.customActivityLabel ?? '',
            onChanged: onName,
            states: {if (!enabled) WidgetState.disabled},
            maxLength: 80,
          ),
        ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.hostCreateRunStyle,
              variant: CatchTextVariant.labelAction,
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                for (final option in createRunStyles)
                  CatchChip.choice(
                    key: ValueKey<String>('create-run-style-${option.name}'),
                    label: l10n.hostCreateRunStyleLabel(style: option.name),
                    selected: option == style,
                    mode: CatchChipMode.single,
                    size: CatchChipSize.sm,
                    onPressed: onRunStyle == null
                        ? null
                        : () => onRunStyle(option),
                  ),
              ],
            ),
            CatchText(
              l10n.hostCreateRunStyleNote(style: style.name),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (profile.assignmentResolution.supported)
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.hostCreateResult,
                variant: CatchTextVariant.labelAction,
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final option in EventSuccessUnitOutcome.values)
                    CatchChip.choice(
                      key: ValueKey<String>('create-result-${option.name}'),
                      label: l10n.hostCreateResultLabel(result: option.name),
                      selected: option == profile.unitOutcome,
                      mode: CatchChipMode.single,
                      size: CatchChipSize.sm,
                      onPressed: onResult == null
                          ? null
                          : () => onResult(option),
                    ),
                ],
              ),
              CatchText(
                l10n.hostCreateResultNote(result: profile.unitOutcome.name),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
      ],
    );
  }
}
