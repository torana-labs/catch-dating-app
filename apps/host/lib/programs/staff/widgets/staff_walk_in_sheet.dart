import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _Field { name, party }

final _limits = <Object, CatchFieldLimits>{
  _Field.name: CatchContractConstraints
      .createProgramWalkInCallablePayloadDisplayName
      .limits
      .needed,
  _Field.party: CatchContractConstraints
      .createProgramWalkInCallablePayloadPartySize
      .limits,
};

/// Adding a walk-in at a function's door: their name, how many came and
/// Add and check in.
class StaffWalkInSheet extends StatefulWidget {
  const StaffWalkInSheet({
    super.key,
    required this.saving,
    required this.onAdd,
    required this.onClose,
    this.error,
    this.name = '',
    this.party = 1,
  });

  /// Who it is about, when the page knows already.
  final String name;
  final int party;

  final bool saving;

  /// Adds the person named, with how many came.
  final void Function(String name, int party) onAdd;
  final VoidCallback onClose;
  final String? error;

  @override
  State<StaffWalkInSheet> createState() => _StaffWalkInSheetState();
}

class _StaffWalkInSheetState extends State<StaffWalkInSheet> {
  late String _name = widget.name;
  late int _party = widget.party;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = _name.trim();
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        key: const ValueKey<String>('staff-walk-in-sheet'),
        [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchTextField(
                key: const ValueKey<String>('staff-walk-in-name'),
                label: l10n.hostStaffDoorWalkInName,
                field: _Field.name,
                mode: CatchTextFieldMode.name,
                autofocus: true,
                value: _name,
                onChanged: (name) => setState(() => _name = name),
              ),
              CatchStepperField(
                key: const ValueKey<String>('staff-walk-in-party'),
                title: l10n.hostStaffDoorCame,
                value: _party,
                field: _Field.party,
                decreaseSemanticLabel: l10n.hostStaffDoorFewer,
                increaseSemanticLabel: l10n.hostStaffDoorMore,
                onChanged: (party) => setState(() => _party = party),
              ),
            ],
          ),
        ],
        title: l10n.hostStaffDoorAddWalkIn,
        error: widget.error,
        primary: CatchDockAction(
          key: const ValueKey<String>('staff-walk-in-add'),
          label: l10n.hostStaffDoorWalkInAdd(count: _party),
          loading: widget.saving,
          onPressed: name.isEmpty ? null : () => widget.onAdd(name, _party),
        ),
        secondary: CatchDockAction(
          label: l10n.hostStaffClose,
          onPressed: widget.onClose,
        ),
      ),
    );
  }
}
