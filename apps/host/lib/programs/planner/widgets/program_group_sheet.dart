import 'dart:async';

import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the group sheet saves. Without a [hotelId] the group has no hotel.
typedef HostProgramGroupDraft = ({
  String label,
  String dimension,
  String? hotelId,
});

/// A guest group, new or existing: its label, what kind of group it is
/// (side, family, friends) and the hotel its guests stay at. It stays
/// open while it saves or deletes.
class HostProgramGroupSheet extends StatefulWidget {
  const HostProgramGroupSheet({
    super.key,
    required this.hotels,
    required this.onSave,
    required this.onDelete,
    this.group,
  });

  final List<ProgramHotel> hotels;

  /// Null makes a new group.
  final ProgramGuestGroupRow? group;

  /// Saves what the sheet holds, and answers null or why it failed.
  final Future<String?> Function(HostProgramGroupDraft draft) onSave;

  /// Deletes [group], and answers the same.
  final Future<String?> Function() onDelete;

  @override
  State<HostProgramGroupSheet> createState() => _HostProgramGroupSheetState();
}

enum _GroupField { label }

final _groupLimits = <Object, CatchFieldLimits>{
  _GroupField.label: CatchContractConstraints
      .upsertProgramGuestGroupCallablePayloadLabel
      .limits,
};

class _HostProgramGroupSheetState extends State<HostProgramGroupSheet>
    with HostProgramSheetSaving {
  late String _label = widget.group?.label ?? '';
  late String? _dimension = widget.group?.dimension;
  late String? _hotelId = widget.group?.hotelId;

  bool _deleting = false;

  Future<void> _delete(ProgramGuestGroupRow group) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.programsGuestsGroupDeleteTitle,
      message: l10n.programsGuestsGroupDeleteMessage(label: group.label),
      confirmLabel: l10n.programsGuestsGroupDelete,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    _deleting = true;
    unawaited(save(widget.onDelete));
  }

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
    final kinds = {
      'side': l10n.hostProgramGroupKindSide,
      'family': l10n.hostProgramGroupKindFamily,
      'friends': l10n.hostProgramGroupKindFriends,
      'work': l10n.hostProgramGroupKindWork,
      // What the server calls the groups of a guest file without a kind.
      'custom': l10n.hostProgramGroupKindOther,
    };
    final dimension = _dimension;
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
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-programme-group-dimension'),
                label: l10n.programsGuestsGroupDimension,
                value: _dimension,
                options: [
                  for (final MapEntry(key: value, value: label)
                      in kinds.entries)
                    CatchSelectionMenuItem(value: value, label: label),
                  // A guest file can bring a kind of its own.
                  if (_dimension case final own? when !kinds.containsKey(own))
                    CatchSelectionMenuItem(value: own, label: own),
                ],
                onChanged: (value) => setState(() => _dimension = value),
              ),
              if (hotels.isEmpty)
                CatchControlField(
                  label: l10n.programsGuestsGroupHotel,
                  child: CatchText(
                    l10n.programsGuestsNoHotelsAvailable,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                )
              else
                CatchChoiceField<String>(
                  key: const ValueKey<String>('host-programme-group-hotel'),
                  label: l10n.programsGuestsGroupHotel,
                  optional: true,
                  placeholder: l10n.programsGuestsGroupNoHotel,
                  value: _hotelId,
                  options: [
                    for (final (id, name) in hotels)
                      CatchSelectionMenuItem(value: id, label: name),
                  ],
                  onChanged: (id) => setState(() => _hotelId = id),
                ),
            ],
          ),
        ],
        key: const ValueKey<String>('host-programme-group-sheet'),
        title: group == null
            ? l10n.programsGuestsGroupNew
            : l10n.programsGuestsGroupEdit,
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-group-save'),
          label: l10n.programsWorkspaceFunctionSave,
          loading: saving && !_deleting,
          onPressed: dimension != null && _label.trim().isNotEmpty
              ? () {
                  final draft = (
                    label: _label.trim(),
                    dimension: dimension,
                    hotelId: _hotelId,
                  );
                  _deleting = false;
                  unawaited(save(() => widget.onSave(draft)));
                }
              : null,
        ),
        secondary: group == null
            ? null
            : CatchDockAction(
                key: const ValueKey<String>('host-programme-group-delete'),
                label: l10n.programsGuestsGroupDelete,
                destructive: true,
                loading: saving && _deleting,
                onPressed: () => unawaited(_delete(group)),
              ),
      ),
    );
  }
}
