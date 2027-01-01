import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/program_create_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which day a date row picks.
enum HostProgramCreateDay { first, last }

enum _CreateField { title }

final _createLimits = <Object, CatchFieldLimits>{
  _CreateField.title: CatchContractConstraints
      .createOrganizerProgramCallablePayloadTitle
      .limits,
};

/// The new program form in board order: what is being planned, its name,
/// its first and last day, and its time zone. The create controller owns
/// the values, validation and the command; this only draws them.
class HostProgramCreateBody extends StatelessWidget {
  const HostProgramCreateBody({
    super.key,
    required this.values,
    required this.showErrors,
    required this.locked,
    required this.today,
    required this.onKind,
    required this.onTitle,
    required this.onDay,
    required this.onTimezone,
    this.error,
  });

  final ProgramCreateValues values;
  final bool showErrors;

  /// The command is on its way or already sent, so nothing can change.
  final bool locked;
  final DateTime today;
  final ValueChanged<ProgramKind> onKind;
  final ValueChanged<String> onTitle;
  final void Function(HostProgramCreateDay which, DateTime day) onDay;
  final ValueChanged<String> onTimezone;

  /// The last failure, already in words.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final errors = showErrors
        ? values.errors
        : const <ProgramCreateField, ProgramCreateValidation>{};
    String? message(ProgramCreateField field) => switch (errors[field]) {
      null => null,
      ProgramCreateValidation.required => l10n.hostProgramCreateRequired,
      ProgramCreateValidation.tooLong => l10n.hostProgramCreateTooLong,
      ProgramCreateValidation.invalidTimezone =>
        l10n.hostProgramCreateTimezoneInvalid,
      ProgramCreateValidation.invalidDate => l10n.hostProgramCreateDateInvalid,
      ProgramCreateValidation.endAfterStart =>
        l10n.hostProgramCreateEndAfterStart,
    };
    final start = values.startsAt;
    final end = values.endsAt;
    final timezone = values.timezone;
    final kinds = [
      ProgramKind.wedding,
      ProgramKind.corporate,
      ProgramKind.other,
    ];
    return CatchFormScope(
      limits: _createLimits,
      child: CatchPageBody.screen(
        children: [
          if (error != null)
            CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              icon: CatchIcons.error,
              body: error!,
            ),
          CatchSection(
            title: l10n.hostProgramCreateWhat,
            footer: switch (message(ProgramCreateField.kind)) {
              null => null,
              final text => CatchText(
                text,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.danger,
              ),
            },
            children: [
              for (final kind in kinds)
                CatchChoiceRow(
                  key: ValueKey<String>(
                    'host-programme-create-kind-${kind.name}',
                  ),
                  contractExemption:
                      'Programme kind for createOrganizerProgram.',
                  title: switch (kind) {
                    ProgramKind.wedding => l10n.hostProgramKindWedding,
                    ProgramKind.corporate => l10n.hostProgramCreateOffsite,
                    _ => l10n.hostProgramCreateOther,
                  },
                  icon: switch (kind) {
                    ProgramKind.wedding => CatchIcons.celebrate,
                    ProgramKind.corporate => CatchIcons.business,
                    _ => CatchIcons.event,
                  },
                  selected: values.kind == kind,
                  onTap: locked ? null : () => onKind(kind),
                ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-create-title'),
                field: _CreateField.title,
                label: l10n.hostProgramCreateName,
                value: values.title,
                example: values.kind == ProgramKind.wedding
                    ? l10n.hostProgramCreateNameWedding
                    : l10n.hostProgramCreateNamePlaceholder,
                mode: CatchTextFieldMode.name,
                error: message(ProgramCreateField.title),
                onChanged: locked ? null : onTitle,
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchDateField(
                key: const ValueKey<String>('host-programme-create-first'),
                label: l10n.hostProgramCreateFirstDay,
                value: start,
                first: today,
                last: programLastPickableDay(today),
                error: message(ProgramCreateField.start),
                onChanged: locked
                    ? null
                    : (day) => onDay(HostProgramCreateDay.first, day!),
              ),
              CatchDateField(
                key: const ValueKey<String>('host-programme-create-last'),
                label: l10n.hostProgramCreateLastDay,
                value: end,
                first: start ?? today,
                last: programLastPickableDay(today),
                error: message(ProgramCreateField.end),
                onChanged: locked
                    ? null
                    : (day) => onDay(HostProgramCreateDay.last, day!),
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              TimeZoneField(
                key: const ValueKey<String>('host-programme-create-timezone'),
                label: l10n.hostProgramCreateTimezone,
                value: timezone.isEmpty ? null : timezone,
                on: start ?? today,
                help: l10n.hostProgramCreateTimezoneHelp,
                error: message(ProgramCreateField.timezone),
                onChanged: locked ? null : (zone) => onTimezone(zone!),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
