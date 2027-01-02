import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Offers a wedding's usual functions on its own days. The planner turns off
/// what they aren't having and names one venue, which every function starts
/// with. Closes with the functions to add.
class HostProgramStarterScheduleSheet extends StatefulWidget {
  const HostProgramStarterScheduleSheet({super.key, required this.program});

  final OrganizerProgramSettings program;

  @override
  State<HostProgramStarterScheduleSheet> createState() =>
      _HostProgramStarterScheduleSheetState();
}

enum _StarterField { venue }

final _starterLimits = <Object, CatchFieldLimits>{
  _StarterField.venue: CatchContractConstraints
      .upsertProgramFunctionCallablePayloadVenueName
      .limits,
};

class _HostProgramStarterScheduleSheetState
    extends State<HostProgramStarterScheduleSheet> {
  late final _schedule = hostWeddingStarterSchedule(widget.program);
  final _left = <HostProgramFunctionChoice>{};
  String _venue = '';

  List<HostProgramFunctionDraft> _drafts(AppLocalizations l10n) => [
    for (final function in _schedule)
      if (!_left.contains(function.choice))
        HostProgramFunctionDraft(
          name: function.choice.label(l10n),
          venue: _venue.trim(),
          startsAt: function.startsAt,
          endsAt: function.endsAt,
          details: ProgramFunctionDetails(
            dressCode: function.choice.dressCode(l10n),
          ),
        ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final drafts = _drafts(l10n);
    return CatchFormScope(
      limits: _starterLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-starter-venue'),
                field: _StarterField.venue,
                label: l10n.hostProgramFunctionVenue,
                help: l10n.hostProgramStarterVenueHelp,
                mode: CatchTextFieldMode.name,
                value: _venue,
                onChanged: (value) => setState(() => _venue = value),
              ),
            ],
          ),
          CatchSection(
            children: [
              for (final function in _schedule)
                CatchSettingRow(
                  key: ValueKey<String>(
                    'host-programme-starter-${function.choice.name}',
                  ),
                  title: function.choice.label(l10n),
                  support: l10n.hostProgramFunctionWhen(
                    day: AppTimeFormatters.weekdayDayMonth(function.startsAt),
                    from: AppTimeFormatters.time(function.startsAt),
                    to: AppTimeFormatters.time(function.endsAt),
                  ),
                  contractExemption: 'Whether the schedule gets this function.',
                  value: !_left.contains(function.choice),
                  onChanged: (on) => setState(
                    () => on
                        ? _left.remove(function.choice)
                        : _left.add(function.choice),
                  ),
                ),
            ],
          ),
        ],
        title: l10n.hostProgramStarterTitle,
        subtitle: l10n.hostProgramStarterBody,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-starter-add'),
          label: l10n.hostProgramStarterAdd(count: drafts.length),
          onPressed: drafts.isEmpty || _venue.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(drafts),
        ),
      ),
    );
  }
}
