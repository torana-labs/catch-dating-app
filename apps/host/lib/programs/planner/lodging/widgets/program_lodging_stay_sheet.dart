import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One guest who already has a room: which group and booked room that is, so
/// the plan leaves them there.
class ProgramLodgingStaySheet extends StatefulWidget {
  const ProgramLodgingStaySheet({
    super.key,
    required this.name,
    required this.parties,
    required this.rooms,
    required this.onSave,
  });

  final String name;
  final Map<String, String> parties;
  final Map<String, String> rooms;
  final Future<void> Function(String partyId, String inventoryId) onSave;

  @override
  State<ProgramLodgingStaySheet> createState() =>
      _ProgramLodgingStaySheetState();
}

class _ProgramLodgingStaySheetState extends State<ProgramLodgingStaySheet>
    with ProgramLodgingSheetSave {
  late String? _partyId = widget.parties.keys.singleOrNull;
  String? _inventoryId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final partyId = _partyId;
    final inventoryId = _inventoryId;
    return CatchSheet.sections(
      [
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchChoiceField<String>(
              label: l10n.hostProgramLodgingParty,
              value: partyId,
              options: [
                for (final MapEntry(:key, :value) in widget.parties.entries)
                  CatchSelectionMenuItem(value: key, label: value),
              ],
              onChanged: (id) => setState(() => _partyId = id),
            ),
            CatchChoiceField<String>(
              label: l10n.hostProgramLodgingRoom,
              placeholder: l10n.hostProgramLodgingPickRoom,
              value: inventoryId,
              options: [
                for (final MapEntry(:key, :value) in widget.rooms.entries)
                  CatchSelectionMenuItem(value: key, label: value),
              ],
              onChanged: (id) => setState(() => _inventoryId = id),
            ),
          ],
        ),
      ],
      title: widget.name,
      error: errorText,
      primary: CatchDockAction(
        label: l10n.hostProgramLodgingAdopt,
        loading: saving,
        onPressed: partyId == null || inventoryId == null
            ? null
            : () => save(() => widget.onSave(partyId, inventoryId)),
      ),
    );
  }
}
