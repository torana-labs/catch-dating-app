import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Rooms held at a hotel, as the sheet leaves them: what
/// `upsertProgramRoomBlock` takes.
@immutable
class HostProgramRoomBlockDraft {
  const HostProgramRoomBlockDraft({
    required this.label,
    required this.roomType,
    required this.totalRooms,
    required this.maxOccupantsPerRoom,
    required this.startsAt,
    required this.endsAt,
    required this.heldForGroupIds,
  });

  final String label;

  /// Empty clears it.
  final String roomType;
  final int totalRooms;
  final int maxOccupantsPerRoom;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<String> heldForGroupIds;
}

/// Adds or changes the rooms held at a hotel: a name, how many rooms, how
/// many people sleep in each, the nights, and which guest groups they are
/// kept for. Save returns a [HostProgramRoomBlockDraft]; nothing is written
/// here.
class HostProgramRoomBlockSheet extends StatefulWidget {
  const HostProgramRoomBlockSheet({
    super.key,
    required this.firstDay,
    required this.lastDay,
    required this.groups,
    this.block,
  });

  /// The program's days, which a new block covers.
  final DateTime firstDay;
  final DateTime lastDay;
  final List<ProgramGuestGroupRow> groups;

  /// The block being changed; null adds one.
  final ProgramRoomBlock? block;

  @override
  State<HostProgramRoomBlockSheet> createState() =>
      _HostProgramRoomBlockSheetState();
}

enum _RoomBlockField { name, roomType }

final _roomBlockLimits = <Object, CatchFieldLimits>{
  _RoomBlockField.name: CatchContractConstraints
      .upsertProgramRoomBlockCallablePayloadLabel
      .limits,
  _RoomBlockField.roomType: CatchContractConstraints
      .upsertProgramRoomBlockCallablePayloadRoomType
      .limits,
};

class _HostProgramRoomBlockSheetState extends State<HostProgramRoomBlockSheet> {
  static const _pickedExemption =
      'Shows what the picker chose; nobody types here.';

  late String _label = widget.block?.label ?? '';
  late String _roomType = widget.block?.roomType ?? '';
  late int _rooms = widget.block?.totalRooms ?? 1;
  late int _sleeps = widget.block?.maxOccupantsPerRoom ?? 2;
  late DateTime _from = widget.block?.startsAt ?? _dayOf(widget.firstDay);
  late DateTime _to = widget.block?.endsAt ?? _checkOut();
  late final Set<String> _groupIds = {...?widget.block?.heldForGroupIds};

  static DateTime _dayOf(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Guests leave the morning after the last night at the earliest.
  DateTime _checkOut() {
    final last = _dayOf(widget.lastDay);
    final next = DateTime(_from.year, _from.month, _from.day + 1);
    return last.isAfter(_dayOf(_from)) ? last : next;
  }

  Future<void> _pick({
    required String title,
    required DateTime from,
    required DateTime firstDate,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showCatchDatePicker(
      context: context,
      initialDate: from.isBefore(firstDate) ? firstDate : from,
      firstDate: firstDate,
      lastDate: _dayOf(widget.lastDay).add(const Duration(days: 60)),
      copy: catchDatePickerCopy(context.l10n),
      title: title,
    );
    if (picked == null || !mounted) return;
    setState(() => onPicked(_dayOf(picked)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final from = AppTimeFormatters.weekdayDayMonth(_from);
    final to = AppTimeFormatters.weekdayDayMonth(_to);
    final label = _label.trim();
    return CatchFormScope(
      limits: _roomBlockLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-program-room-block-name'),
                field: _RoomBlockField.name,
                label: l10n.hostProgramRoomBlockName,
                example: l10n.hostProgramRoomBlockNameHint,
                value: _label,
                onChanged: (value) => setState(() => _label = value),
              ),
              CatchTextField(
                key: const ValueKey<String>('host-program-room-block-type'),
                field: _RoomBlockField.roomType,
                label: l10n.hostProgramRoomBlockType,
                example: l10n.hostProgramRoomBlockTypeHint,
                optional: true,
                value: _roomType,
                onChanged: (value) => setState(() => _roomType = value),
              ),
              CatchFieldLanes.paired(
                values: ['$_rooms', '$_sleeps'],
                children: [
                  CatchStepperField(
                    key: const ValueKey<String>(
                      'host-program-room-block-rooms',
                    ),
                    title: l10n.hostProgramRoomBlockRooms,
                    contractExemption: 'How many rooms the hotel holds.',
                    value: _rooms,
                    min: 1,
                    max: 500,
                    decreaseSemanticLabel: l10n.hostProgramRoomBlockRoomsFewer,
                    increaseSemanticLabel: l10n.hostProgramRoomBlockRoomsMore,
                    onChanged: (value) => setState(() => _rooms = value),
                  ),
                  CatchStepperField(
                    key: const ValueKey<String>(
                      'host-program-room-block-sleeps',
                    ),
                    title: l10n.hostProgramRoomBlockSleeps,
                    contractExemption: 'The most people in each room.',
                    value: _sleeps,
                    min: 1,
                    max: 20,
                    decreaseSemanticLabel: l10n.hostProgramRoomBlockSleepsFewer,
                    increaseSemanticLabel: l10n.hostProgramRoomBlockSleepsMore,
                    onChanged: (value) => setState(() => _sleeps = value),
                  ),
                ],
              ),
              CatchFieldLanes.paired(
                values: [from, to],
                children: [
                  MergeSemantics(
                    child: CatchField.input(
                      key: ValueKey<String>(
                        'host-program-room-block-from-$from',
                      ),
                      copy: copy,
                      title: l10n.hostProgramRoomBlockFrom,
                      contractExemption: _pickedExemption,
                      initialValue: from,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(
                        _pick(
                          title: l10n.hostProgramRoomBlockFrom,
                          from: _from,
                          firstDate: _dayOf(
                            widget.firstDay,
                          ).subtract(const Duration(days: 60)),
                          onPicked: (day) {
                            // A later check-in keeps the number of nights.
                            final nights = _to.difference(_from);
                            _from = day;
                            if (!_to.isAfter(day)) _to = day.add(nights);
                          },
                        ),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: CatchField.input(
                      key: ValueKey<String>('host-program-room-block-to-$to'),
                      copy: copy,
                      title: l10n.hostProgramRoomBlockTo,
                      contractExemption: _pickedExemption,
                      initialValue: to,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(
                        _pick(
                          title: l10n.hostProgramRoomBlockTo,
                          from: _to,
                          firstDate: DateTime(
                            _from.year,
                            _from.month,
                            _from.day + 1,
                          ),
                          onPicked: (day) => _to = day,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (widget.groups.isNotEmpty)
            CatchSection(
              title: l10n.hostProgramRoomBlockGroups,
              dividers: CatchSectionPlacement.none,
              footer: CatchText(
                l10n.hostProgramRoomBlockGroupsHelp,
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g6,
                  wrap: true,
                  children: [
                    for (final group in widget.groups)
                      CatchChip.choice(
                        key: ValueKey<String>(
                          'host-program-room-block-group-${group.groupId}',
                        ),
                        label: group.label,
                        selected: _groupIds.contains(group.groupId),
                        mode: CatchChipMode.multiple,
                        size: CatchChipSize.sm,
                        onPressed: () => setState(
                          () => _groupIds.contains(group.groupId)
                              ? _groupIds.remove(group.groupId)
                              : _groupIds.add(group.groupId),
                        ),
                      ),
                  ],
                ),
              ],
            ),
        ],
        key: const ValueKey<String>('host-program-room-block-sheet'),
        title: widget.block == null
            ? l10n.hostProgramRoomBlockNew
            : l10n.hostProgramRoomBlockEdit,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-program-room-block-save'),
          label: l10n.hostProgramSave,
          onPressed: label.isEmpty || !_to.isAfter(_from)
              ? null
              : () => Navigator.of(context).pop(
                  HostProgramRoomBlockDraft(
                    label: label,
                    roomType: _roomType.trim(),
                    totalRooms: _rooms,
                    maxOccupantsPerRoom: _sleeps,
                    startsAt: _from,
                    endsAt: _to,
                    heldForGroupIds: _groupIds.toList()..sort(),
                  ),
                ),
        ),
      ),
    );
  }
}
