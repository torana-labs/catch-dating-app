import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// People who share one room, and where that room has to be.
typedef ProgramLodgingParty = ({
  Set<String> guestIds,
  bool confirmed,
  int priority,
  String roomType,
  String? hotelId,
  String? inventoryId,
  String zone,
});

enum _Field { priority, roomType, zone }

final _limits = <Object, CatchFieldLimits>{
  _Field.priority: CatchContractConstraints
      .programLodgingConfigDocumentPartiesItemsPriority
      .limits,
  _Field.roomType: CatchContractConstraints
      .programLodgingConfigDocumentPartiesItemsRequiredRoomType
      .limits
      .whenGiven,
  _Field.zone: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsZoneId
      .limits
      .whenGiven,
};

/// Who shares a room, whether they agreed, and what their room has to be.
class ProgramLodgingPartySheet extends StatefulWidget {
  const ProgramLodgingPartySheet({
    super.key,
    required this.guests,
    required this.hotels,
    required this.rooms,
    required this.onSave,
    this.party,
    this.onRemove,
  });

  /// Guests who need a room and share none yet, and this group's own, by id.
  final Map<String, String> guests;
  final Map<String, String> hotels;
  final Map<String, String> rooms;

  /// The group being changed; null adds one.
  final ProgramLodgingParty? party;
  final Future<void> Function(ProgramLodgingParty party) onSave;

  /// Null once one of them has checked in.
  final Future<void> Function()? onRemove;

  @override
  State<ProgramLodgingPartySheet> createState() =>
      _ProgramLodgingPartySheetState();
}

class _ProgramLodgingPartySheetState extends State<ProgramLodgingPartySheet>
    with ProgramLodgingSheetSave {
  late final Set<String> _guestIds = {...?widget.party?.guestIds};
  late bool _confirmed = widget.party?.confirmed ?? false;
  late int _priority = widget.party?.priority ?? 0;
  late String _roomType = widget.party?.roomType ?? '';
  late String? _hotelId = widget.party?.hotelId;
  late String? _inventoryId = widget.party?.inventoryId;
  late String _zone = widget.party?.zone ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              for (final MapEntry(:key, :value) in widget.guests.entries)
                CatchPersonRow.pick(
                  key: ValueKey<String>('lodging-party-guest-$key'),
                  name: value,
                  selected: _guestIds.contains(key),
                  onChanged: (picked) => setState(
                    () => picked ? _guestIds.add(key) : _guestIds.remove(key),
                  ),
                ),
            ],
          ),
          CatchSection(
            children: [
              CatchSettingRow(
                key: const ValueKey<String>('lodging-party-confirmed'),
                title: l10n.hostProgramLodgingConfirmed,
                contractExemption: 'Saved with the whole room setup.',
                value: _confirmed,
                onChanged: (value) => setState(() => _confirmed = value),
              ),
            ],
          ),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchStepperField(
                title: l10n.hostProgramLodgingPriority,
                field: _Field.priority,
                value: _priority,
                onChanged: (value) => setState(() => _priority = value),
              ),
              CatchTextField(
                field: _Field.roomType,
                label: l10n.hostProgramLodgingRoomType,
                optional: true,
                value: _roomType,
                onChanged: (value) => setState(() => _roomType = value),
              ),
              CatchChoiceField<String>(
                label: l10n.hostProgramLodgingPinHotel,
                placeholder: l10n.hostProgramLodgingAnyHotel,
                optional: true,
                value: _hotelId,
                options: [
                  for (final MapEntry(:key, :value) in widget.hotels.entries)
                    CatchSelectionMenuItem(value: key, label: value),
                ],
                onChanged: (id) => setState(() => _hotelId = id),
              ),
              CatchChoiceField<String>(
                label: l10n.hostProgramLodgingPinRoom,
                placeholder: l10n.hostProgramLodgingAnyRoom,
                optional: true,
                value: _inventoryId,
                options: [
                  for (final MapEntry(:key, :value) in widget.rooms.entries)
                    CatchSelectionMenuItem(value: key, label: value),
                ],
                onChanged: (id) => setState(() => _inventoryId = id),
              ),
              CatchTextField(
                field: _Field.zone,
                label: l10n.hostProgramLodgingPinZone,
                optional: true,
                value: _zone,
                onChanged: (value) => setState(() => _zone = value),
              ),
            ],
          ),
        ],
        title: l10n.hostProgramLodgingParty,
        subtitle: widget.party != null && widget.onRemove == null
            ? l10n.hostProgramLodgingSharingKept
            : l10n.hostProgramLodgingSharingHint,
        error: errorText,
        primary: CatchDockAction(
          key: const ValueKey<String>('lodging-party-save'),
          label: l10n.hostProgramLodgingAddParty,
          loading: saving,
          onPressed: _guestIds.isEmpty
              ? null
              : () => save(
                  () => widget.onSave((
                    guestIds: _guestIds,
                    confirmed: _confirmed,
                    priority: _priority,
                    roomType: _roomType.trim(),
                    hotelId: _hotelId,
                    inventoryId: _inventoryId,
                    zone: _zone.trim(),
                  )),
                ),
        ),
        secondary: switch (widget.onRemove) {
          final remove? => CatchDockAction(
            label: l10n.hostProgramLodgingRemove,
            destructive: true,
            onPressed: () => save(remove),
          ),
          null => null,
        },
      ),
    );
  }
}
