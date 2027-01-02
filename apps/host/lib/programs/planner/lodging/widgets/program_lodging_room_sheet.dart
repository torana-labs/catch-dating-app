import 'package:catch_host_app/programs/planner/lodging/program_lodging_sheet_save.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One booked room as the hotel described it.
typedef ProgramLodgingRoom = ({
  String contractId,
  String zone,
  String building,
  String floor,
  String wing,
  String label,
  String roomType,
  int beds,
  int occupants,
  List<String> features,
  Set<String> partIds,
  String arrival,
  String departure,
});

/// Rooms the hotel holds, which a booked room comes from.
typedef ProgramLodgingContract = ({
  String label,
  int maxOccupants,
  String arrival,
  String departure,
});

enum _Field { zone, building, floor, wing, label, roomType, beds, occupants }

final _limits = <Object, CatchFieldLimits>{
  _Field.zone: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsZoneId
      .limits
      .needed,
  _Field.building: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsBuilding
      .limits
      .whenGiven,
  _Field.floor: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsFloor
      .limits
      .whenGiven,
  _Field.wing: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsWing
      .limits
      .whenGiven,
  _Field.label: CatchContractConstraints
      .programLodgingConfigDocumentLabelsItemsRoomLabel
      .limits
      .whenGiven,
  _Field.roomType: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsRoomType
      .limits
      .needed,
  _Field.beds: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsBeds
      .limits,
  _Field.occupants: CatchContractConstraints
      .programLodgingConfigDocumentRoomsItemsMaxOccupants
      .limits,
};

/// One booked room: which held rooms it is from, where it is, who fits and
/// when it is yours.
class ProgramLodgingRoomSheet extends StatefulWidget {
  const ProgramLodgingRoomSheet({
    super.key,
    required this.contracts,
    required this.parts,
    required this.onSave,
    this.room,
    this.onRemove,
  });

  final Map<String, ProgramLodgingContract> contracts;

  /// The other rooms, which a villa can be made of, by id.
  final Map<String, String> parts;

  /// The room being changed; null adds one.
  final ProgramLodgingRoom? room;
  final Future<void> Function(ProgramLodgingRoom room) onSave;

  /// Null while someone stays in it or has to have it.
  final Future<void> Function()? onRemove;

  @override
  State<ProgramLodgingRoomSheet> createState() =>
      _ProgramLodgingRoomSheetState();
}

class _ProgramLodgingRoomSheetState extends State<ProgramLodgingRoomSheet>
    with ProgramLodgingSheetSave {
  late String? _contractId = widget.room?.contractId;
  late String _zone = widget.room?.zone ?? '';
  late String _building = widget.room?.building ?? '';
  late String _floor = widget.room?.floor ?? '';
  late String _wing = widget.room?.wing ?? '';
  late String _label = widget.room?.label ?? '';
  late String _roomType = widget.room?.roomType ?? '';
  late int _beds = widget.room?.beds ?? 1;
  late int _occupants = widget.room?.occupants ?? 1;
  late String _features = widget.room?.features.join(', ') ?? '';
  late final Set<String> _partIds = {...?widget.room?.partIds};
  late String? _arrival = widget.room?.arrival;
  late String? _departure = widget.room?.departure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final contractId = _contractId;
    final contract = widget.contracts[contractId];
    final arrival = _arrival;
    final departure = _departure;
    final days = programLodgingYears(arrival);
    final featuresError = programLodgingFeaturesError(
      l10n,
      _features,
      all: CatchContractConstraints
          .programLodgingConfigDocumentRoomsItemsVerifiedFeatures,
      each: CatchContractConstraints
          .programLodgingConfigDocumentRoomsItemsVerifiedFeaturesItems,
    );
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchChoiceField<String>(
                key: const ValueKey<String>('lodging-room-contract'),
                label: l10n.hostProgramLodgingContract,
                value: contractId,
                options: [
                  for (final MapEntry(:key, :value) in widget.contracts.entries)
                    CatchSelectionMenuItem(value: key, label: value.label),
                ],
                onChanged: (id) => setState(() {
                  _contractId = id;
                  final held = widget.contracts[id]!;
                  if (_occupants > held.maxOccupants) {
                    _occupants = held.maxOccupants;
                  }
                  if (widget.room == null) {
                    _arrival = held.arrival;
                    _departure = held.departure;
                  }
                }),
              ),
              CatchTextField(
                key: const ValueKey<String>('lodging-room-type'),
                field: _Field.roomType,
                label: l10n.hostProgramLodgingRoomType,
                value: _roomType,
                onChanged: (value) => setState(() => _roomType = value),
              ),
              CatchTextField(
                key: const ValueKey<String>('lodging-room-zone'),
                field: _Field.zone,
                label: l10n.hostProgramLodgingZone,
                value: _zone,
                onChanged: (value) => setState(() => _zone = value),
              ),
              CatchTextField(
                field: _Field.label,
                label: l10n.hostProgramLodgingRoomNumber,
                help: l10n.hostProgramLodgingRoomNumberHelp,
                optional: true,
                value: _label,
                onChanged: (value) => setState(() => _label = value),
              ),
              CatchTextField(
                field: _Field.building,
                label: l10n.hostProgramLodgingBuilding,
                optional: true,
                value: _building,
                onChanged: (value) => setState(() => _building = value),
              ),
              CatchTextField(
                field: _Field.floor,
                label: l10n.hostProgramLodgingFloor,
                optional: true,
                value: _floor,
                onChanged: (value) => setState(() => _floor = value),
              ),
              CatchTextField(
                field: _Field.wing,
                label: l10n.hostProgramLodgingWing,
                optional: true,
                value: _wing,
                onChanged: (value) => setState(() => _wing = value),
              ),
              CatchStepperField(
                title: l10n.hostProgramLodgingRoomBeds,
                field: _Field.beds,
                value: _beds,
                onChanged: (value) => setState(() => _beds = value),
              ),
              CatchStepperField(
                title: l10n.hostProgramLodgingOccupants,
                field: _Field.occupants,
                max: contract?.maxOccupants,
                value: _occupants,
                onChanged: (value) => setState(() => _occupants = value),
              ),
              CatchTextField(
                // No contract: each word is a feature of its own, and
                // programLodgingFeaturesError checks them.
                label: l10n.hostProgramLodgingRoomFeatures,
                help: l10n.hostProgramLodgingFeaturesHelp,
                optional: true,
                value: _features,
                error: featuresError,
                onChanged: (value) => setState(() => _features = value),
              ),
              CatchDateField(
                label: l10n.hostProgramLodgingArrival,
                value: programLodgingDate(arrival),
                first: days.first,
                last: days.last,
                onChanged: (day) => setState(
                  () => _arrival = day == null ? null : programLodgingKey(day),
                ),
              ),
              CatchDateField(
                label: l10n.hostProgramLodgingDeparture,
                value: programLodgingDate(departure),
                first: days.first,
                last: days.last,
                opensOn: programLodgingDate(arrival),
                onChanged: (day) => setState(
                  () =>
                      _departure = day == null ? null : programLodgingKey(day),
                ),
              ),
            ],
          ),
          if (widget.parts.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramLodgingResources,
              note: l10n.hostProgramLodgingResourcesHint,
              children: [
                for (final MapEntry(:key, :value) in widget.parts.entries)
                  CatchSettingRow(
                    title: value,
                    value: _partIds.contains(key),
                    onChanged: (part) => setState(
                      () => part ? _partIds.add(key) : _partIds.remove(key),
                    ),
                  ),
              ],
            ),
        ],
        title: widget.room == null
            ? l10n.hostProgramLodgingAddRoom
            : l10n.hostProgramLodgingRoom,
        subtitle: widget.room != null && widget.onRemove == null
            ? l10n.hostProgramLodgingRoomKept
            : l10n.hostProgramLodgingInventoryHint,
        error: errorText,
        primary: CatchDockAction(
          key: const ValueKey<String>('lodging-room-save'),
          label: l10n.hostProgramLodgingAddInventory,
          loading: saving,
          onPressed:
              contractId == null ||
                  arrival == null ||
                  departure == null ||
                  departure.compareTo(arrival) <= 0 ||
                  _zone.trim().isEmpty ||
                  _roomType.trim().isEmpty ||
                  featuresError != null
              ? null
              : () => save(
                  () => widget.onSave((
                    contractId: contractId,
                    zone: _zone.trim(),
                    building: _building.trim(),
                    floor: _floor.trim(),
                    wing: _wing.trim(),
                    label: _label.trim(),
                    roomType: _roomType.trim(),
                    beds: _beds,
                    occupants: _occupants,
                    features: programLodgingFeatures(_features),
                    partIds: _partIds,
                    arrival: arrival,
                    departure: departure,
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
