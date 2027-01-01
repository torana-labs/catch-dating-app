import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Which bigger groups one group is part of.
class ProgramLodgingGroupSheet extends StatefulWidget {
  const ProgramLodgingGroupSheet({
    super.key,
    required this.name,
    required this.groups,
    required this.parentIds,
    required this.onSave,
  });

  final String name;

  /// Every other group, by id.
  final Map<String, String> groups;
  final Set<String> parentIds;
  final Future<void> Function(Set<String> parentIds) onSave;

  @override
  State<ProgramLodgingGroupSheet> createState() =>
      _ProgramLodgingGroupSheetState();
}

class _ProgramLodgingGroupSheetState extends State<ProgramLodgingGroupSheet>
    with ProgramLodgingSheetSave {
  late final Set<String> _parentIds = {...widget.parentIds};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          title: l10n.hostProgramLodgingParents,
          children: [
            for (final MapEntry(:key, :value) in widget.groups.entries)
              CatchSettingRow(
                title: value,
                contractExemption: 'Saved with the whole room setup.',
                value: _parentIds.contains(key),
                onChanged: (part) => setState(
                  () => part ? _parentIds.add(key) : _parentIds.remove(key),
                ),
              ),
          ],
        ),
      ],
      title: widget.name,
      error: errorText,
      primary: CatchDockAction(
        label: l10n.hostProgramSave,
        loading: saving,
        onPressed: () => save(() => widget.onSave(_parentIds)),
      ),
    );
  }
}
