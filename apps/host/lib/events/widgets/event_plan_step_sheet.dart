import 'package:catch_kernel/business_rules.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _StepField { title, note }

/// One run-of-show step in a sheet: what happens, how many
/// minutes and the host's note, with Save step and, for a step already in
/// the plan, Remove step.
///
/// The sheet holds only the text being typed; the screen saves the step.
class HostEventPlanStepSheet extends StatefulWidget {
  const HostEventPlanStepSheet({
    super.key,
    required this.step,
    required this.isNew,
    required this.onSave,
    this.onRemove,
    this.saving = false,
    this.saveError,
  });

  /// The step as it is now; a new step's id is already chosen.
  final EventSuccessPlanStep step;

  /// The step is not in the plan yet, so there is nothing to remove.
  final bool isNew;
  final ValueChanged<EventSuccessPlanStep> onSave;

  /// Takes the step out of the plan; null when it cannot be removed.
  final VoidCallback? onRemove;
  final bool saving;

  /// Why the last save did not go through; what was typed stays.
  final Object? saveError;

  @override
  State<HostEventPlanStepSheet> createState() => _HostEventPlanStepSheetState();
}

class _HostEventPlanStepSheetState extends State<HostEventPlanStepSheet> {
  late String _title = widget.step.title;
  late String _note = widget.step.hostInstruction;
  late int _minutes = widget.step.durationMinutes.clamp(
    1,
    BusinessRules.eventMaxDurationMinutes,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = _title.trim();
    final error = widget.saveError;
    return CatchFormScope(
      // No contract: the plan's step texts, which the save checks as well.
      limits: const {
        _StepField.title: CatchFieldLimits(maxLength: 80),
        _StepField.note: CatchFieldLimits(maxLength: 300),
      },
      child: CatchSheet.sections(
        [
          CatchStack(
            children: [
              CatchTextField(
                // No contract: see the limits above.
                key: const ValueKey<String>('host-event-plan-step-title'),
                field: _StepField.title,
                label: l10n.hostEventsPlanStepTitle,
                value: _title,
                onChanged: (value) => setState(() => _title = value),
              ),
              CatchTextField.paragraph(
                // No contract: see the limits above.
                key: const ValueKey<String>('host-event-plan-step-note'),
                field: _StepField.note,
                label: l10n.hostEventsPlanStepNote,
                value: _note,
                optional: true,
                onChanged: (value) => setState(() => _note = value),
              ),
              CatchStepperField(
                key: const ValueKey<String>('host-event-plan-step-minutes'),
                title: l10n.hostEventsPlanStepMinutes,
                contractExemption: 'Saved with the step of the plan.',
                value: _minutes,
                min: 1,
                max: BusinessRules.eventMaxDurationMinutes,
                decreaseSemanticLabel: l10n.hostEventsPlanStepFewerMinutes,
                increaseSemanticLabel: l10n.hostEventsPlanStepMoreMinutes,
                onChanged: (value) => setState(() => _minutes = value),
              ),
            ],
          ),
        ],
        key: const ValueKey<String>('host-event-plan-step-sheet'),
        title: widget.isNew
            ? l10n.hostEventsPlanNewStep
            : l10n.hostEventsPlanEditStep,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-event-plan-step-save'),
          label: l10n.hostEventsPlanStepSave,
          loading: widget.saving,
          onPressed: title.isEmpty
              ? null
              : () => widget.onSave(
                  widget.step.copyWith(
                    title: title,
                    hostInstruction: _note.trim(),
                    durationMinutes: _minutes,
                  ),
                ),
        ),
        secondary: widget.isNew || widget.onRemove == null
            ? null
            : CatchDockAction(
                key: const ValueKey<String>('host-event-plan-step-remove'),
                label: l10n.hostEventsPlanStepRemove,
                destructive: true,
                onPressed: widget.onRemove,
              ),
        error: error == null
            ? null
            : appErrorMessage(
                error,
                l10n: l10n,
                context: AppErrorContext.event,
              ),
      ),
    );
  }
}
