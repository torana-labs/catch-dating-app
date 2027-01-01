import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the group sheet asks for: save the group with its label, kind and
/// hotel, or delete it.
@immutable
class HostProgramGroupDecision {
  const HostProgramGroupDecision.save({
    required String this.label,
    required String this.dimension,
    this.hotelId,
  }) : delete = false;

  const HostProgramGroupDecision.delete()
    : label = null,
      dimension = null,
      hotelId = null,
      delete = true;

  final String? label;
  final String? dimension;

  /// Null leaves the group without a hotel.
  final String? hotelId;
  final bool delete;
}

/// A guest group, new or existing: its label, what kind of group it is
/// (side, family, friends) and the hotel its guests stay at. Save or Delete
/// returns a [HostProgramGroupDecision]; nothing is written here.
class HostProgramGroupSheet extends StatefulWidget {
  const HostProgramGroupSheet({super.key, required this.hotels, this.group});

  final List<ProgramHotel> hotels;

  /// Null makes a new group.
  final ProgramGuestGroupRow? group;

  @override
  State<HostProgramGroupSheet> createState() => _HostProgramGroupSheetState();
}

enum _GroupField { label, dimension }

final _groupLimits = <Object, CatchFieldLimits>{
  _GroupField.label: CatchContractConstraints
      .upsertProgramGuestGroupCallablePayloadLabel
      .limits,
  _GroupField.dimension: CatchContractConstraints
      .upsertProgramGuestGroupCallablePayloadDimension
      .limits,
};

class _HostProgramGroupSheetState extends State<HostProgramGroupSheet> {
  late String _label = widget.group?.label ?? '';
  late String _dimension = widget.group?.dimension ?? '';
  late String? _hotelId = widget.group?.hotelId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final group = widget.group;
    final hotels = [
      for (final hotel in widget.hotels) (hotel.hotelId, hotel.name),
      if (group?.hotelId case final existing?)
        if (!widget.hotels.any((hotel) => hotel.hotelId == existing))
          (existing, l10n.programsGuestsHotelUnavailable),
    ];
    final valid = _label.trim().isNotEmpty && _dimension.trim().isNotEmpty;
    return CatchFormScope(
      limits: _groupLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-group-label'),
                field: _GroupField.label,
                label: l10n.programsGuestsGroupLabel,
                mode: CatchTextFieldMode.name,
                value: _label,
                onChanged: (value) => setState(() => _label = value),
              ),
              CatchTextField(
                key: const ValueKey<String>('host-programme-group-dimension'),
                field: _GroupField.dimension,
                label: l10n.programsGuestsGroupDimension,
                example: l10n.programsGuestsGroupDimensionHint,
                value: _dimension,
                onChanged: (value) => setState(() => _dimension = value),
              ),
              CatchControlField(
                label: l10n.programsGuestsGroupHotel,
                child: hotels.isEmpty
                    ? CatchText(
                        l10n.programsGuestsNoHotelsAvailable,
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      )
                    : CatchStack(
                        direction: CatchStackDirection.row,
                        gap: CatchStackGap.g6,
                        wrap: true,
                        children: [
                          CatchChip.choice(
                            key: const ValueKey<String>(
                              'host-programme-group-no-hotel',
                            ),
                            label: l10n.programsGuestsGroupNoHotel,
                            selected: _hotelId == null,
                            mode: CatchChipMode.single,
                            size: CatchChipSize.sm,
                            onPressed: () => setState(() => _hotelId = null),
                          ),
                          for (final (id, name) in hotels)
                            CatchChip.choice(
                              key: ValueKey<String>(
                                'host-programme-group-hotel-$id',
                              ),
                              label: name,
                              selected: _hotelId == id,
                              mode: CatchChipMode.single,
                              size: CatchChipSize.sm,
                              onPressed: () => setState(() => _hotelId = id),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ],
        key: const ValueKey<String>('host-programme-group-sheet'),
        title: group == null
            ? l10n.programsGuestsGroupNew
            : l10n.programsGuestsGroupEdit,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-group-save'),
          label: l10n.programsWorkspaceFunctionSave,
          onPressed: valid
              ? () => Navigator.of(context).pop(
                  HostProgramGroupDecision.save(
                    label: _label.trim(),
                    dimension: _dimension.trim(),
                    hotelId: _hotelId,
                  ),
                )
              : null,
        ),
        secondary: group == null
            ? null
            : CatchDockAction(
                key: const ValueKey<String>('host-programme-group-delete'),
                label: l10n.programsGuestsGroupDelete,
                destructive: true,
                onPressed: () => Navigator.of(
                  context,
                ).pop(const HostProgramGroupDecision.delete()),
              ),
      ),
    );
  }
}
