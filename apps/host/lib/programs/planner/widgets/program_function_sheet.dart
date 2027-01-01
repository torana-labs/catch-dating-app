import 'dart:async';
import 'dart:math' as math;

import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the planner find a venue on the map, opening on [current]. Null when
/// they go back without choosing.
typedef HostProgramVenuePicker =
    Future<ProgramVenuePin?> Function({
      ProgramVenuePin? current,
      String? label,
    });

/// What the function sheet saves through `upsertProgramFunction`.
@immutable
class HostProgramFunctionDraft {
  const HostProgramFunctionDraft({
    required this.name,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    this.details = const ProgramFunctionDetails(),
  });

  final String name;
  final String venue;
  final DateTime startsAt;
  final DateTime endsAt;
  final ProgramFunctionDetails details;
}

enum _FunctionField { name, venue, wear, guestNote }

final _functionLimits = <Object, CatchFieldLimits>{
  _FunctionField.name:
      CatchContractConstraints.upsertProgramFunctionCallablePayloadName.limits,
  _FunctionField.venue: CatchContractConstraints
      .upsertProgramFunctionCallablePayloadVenueName
      .limits,
  _FunctionField.wear: CatchContractConstraints
      .upsertProgramFunctionCallablePayloadDressCode
      .limits,
  _FunctionField.guestNote: CatchContractConstraints
      .upsertProgramFunctionCallablePayloadInstructions
      .limits,
};

const _timeExemption =
    'Shows the picked time; the time picker sets it, not typing.';

/// Adds or edits a function: its name, venue, day and times, and what guests
/// are told about it. A new one takes a ready-made name or the planner's own.
/// The day is one of the program's days, and the times come from the time picker.
/// An end at or before the start is the next morning, as a late reception's
/// is.
class HostProgramFunctionSheet extends StatefulWidget {
  const HostProgramFunctionSheet({
    super.key,
    required this.program,
    this.function,
    this.onPickVenue,
  });

  final OrganizerProgramSettings program;

  /// Opens the map; null leaves the map row out.
  final HostProgramVenuePicker? onPickVenue;

  /// The function being edited; null adds one.
  final OrganizerFunctionDetail? function;

  @override
  State<HostProgramFunctionSheet> createState() =>
      _HostProgramFunctionSheetState();
}

class _HostProgramFunctionSheetState extends State<HostProgramFunctionSheet> {
  late String _name = widget.function?.name ?? '';
  late String _venue = widget.function?.venueName ?? '';
  late String _wear = widget.function?.dressCode ?? '';
  late String _guestNote = widget.function?.instructions ?? '';
  late ProgramVenuePin? _pin = widget.function?.venuePin;
  late bool _checkIn = widget.function?.checkInEnabled ?? true;

  /// A new function's ready-made name; null until one is chosen.
  HostProgramFunctionChoice? _choice;

  /// A ready-made name brings its usual times until a time is picked.
  late bool _timesPicked = widget.function != null;
  late DateTime _day = _dayOf(
    widget.function?.startsAt ?? widget.program.startsAt,
  );
  late TimeOfDay _start = _timeOf(widget.function?.startsAt, orHour: 18);
  late TimeOfDay _end = _timeOf(widget.function?.endsAt, orHour: 22);

  static DateTime _dayOf(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static TimeOfDay _timeOf(DateTime? value, {required int orHour}) =>
      value == null
      ? TimeOfDay(hour: orHour, minute: 0)
      : TimeOfDay.fromDateTime(value);

  List<DateTime> get _days {
    final days = hostProgramDays(widget.program);
    if (!days.contains(_day)) days.insert(0, _day);
    return days;
  }

  DateTime get _startsAt =>
      DateTime(_day.year, _day.month, _day.day, _start.hour, _start.minute);

  DateTime get _endsAt => DateTime(
    _day.year,
    _day.month,
    _day.day + (_end.isAfter(_start) ? 0 : 1),
    _end.hour,
    _end.minute,
  );

  /// A new start keeps the function's length, as Create event's does.
  void _moveStart(TimeOfDay start) {
    final length = _endsAt.difference(_startsAt);
    _start = start;
    _end = TimeOfDay.fromDateTime(_startsAt.add(length));
  }

  void _choose(HostProgramFunctionChoice choice) {
    if (choice == _choice) return;
    setState(() {
      _choice = choice;
      if (choice == HostProgramFunctionChoice.other) {
        _name = '';
        return;
      }
      _name = choice.label(context.l10n);
      if (_timesPicked) return;
      _start = TimeOfDay(hour: choice.startHour, minute: 0);
      _end = TimeOfDay(hour: (choice.startHour + choice.hours) % 24, minute: 0);
    });
  }

  Future<void> _pickVenue(HostProgramVenuePicker pick) async {
    final pin = await pick(current: _pin, label: _given(_venue));
    if (pin == null || !mounted) return;
    setState(() {
      _pin = pin;
      _venue = pin.name.characters
          .take(
            CatchContractConstraints
                .upsertProgramFunctionCallablePayloadVenueName
                .maxLength!,
          )
          .toString();
    });
  }

  static String? _given(String typed) {
    final text = typed.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _pick({
    required String title,
    required TimeOfDay from,
    required ValueChanged<TimeOfDay> onPicked,
  }) async {
    final picked = await showCatchTimePicker(
      context: context,
      copy: catchTimePickerCopy(context.l10n),
      initialTime: from,
      title: title,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _timesPicked = true;
      onPicked(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final start = AppTimeFormatters.time(_startsAt);
    final endsAt = _endsAt;
    // An end past midnight names its day.
    final end = endsAt.day == _day.day
        ? AppTimeFormatters.time(endsAt)
        : '${AppTimeFormatters.shortWeekday(endsAt)} '
              '${AppTimeFormatters.time(endsAt)}';
    final ready =
        _given(_name) != null && _given(_venue) != null && _start != _end;
    final pin = _pin;
    final onPickVenue = widget.onPickVenue;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return CatchFormScope(
      limits: _functionLimits,
      child: CatchSheet.sections(
        [
          if (widget.function == null)
            CatchSection(
              title: l10n.hostProgramFunctionName,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchChoiceInput<HostProgramFunctionChoice>(
                  values: HostProgramFunctionChoice.of(widget.program.kind),
                  itemLabelBuilder: (choice) => choice.label(l10n),
                  itemKeyBuilder: (choice) => ValueKey<String>(
                    'host-programme-function-choice-${choice.name}',
                  ),
                  selected: {?_choice},
                  mode: CatchChipMode.single,
                  onChanged: (selected) => _choose(selected.single),
                ),
              ],
            ),
          CatchSection(
            children: [
              if (widget.function != null ||
                  _choice == HostProgramFunctionChoice.other)
                CatchTextField(
                  key: const ValueKey<String>('host-programme-function-name'),
                  field: _FunctionField.name,
                  label: l10n.hostProgramFunctionOwnName,
                  mode: CatchTextFieldMode.name,
                  autofocus: widget.function == null,
                  value: _name,
                  onChanged: (value) => setState(() => _name = value),
                ),
              CatchTextField(
                key: const ValueKey<String>('host-programme-function-venue'),
                field: _FunctionField.venue,
                label: l10n.hostProgramFunctionVenue,
                mode: CatchTextFieldMode.name,
                value: _venue,
                onChanged: (value) => setState(() => _venue = value),
              ),
              if (onPickVenue != null)
                CatchPickerField(
                  key: const ValueKey<String>('host-programme-function-map'),
                  label: l10n.hostProgramFunctionMap,
                  text: pin == null ? null : pin.address ?? pin.name,
                  placeholder: l10n.hostProgramFunctionMapEmpty,
                  icon: CatchIcons.map,
                  optional: true,
                  onOpen: () => unawaited(_pickVenue(onPickVenue)),
                  onClear: () => setState(() => _pin = null),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramFunctionDay,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchRail(
                label: l10n.hostProgramFunctionDay,
                // Days widen with large text; the strip scrolls.
                itemWidth: 48 * math.max(1, textScale),
                wrap: CatchRailMode.never,
                children: [
                  for (final day in _days)
                    CatchChoiceTile(
                      key: ValueKey<String>(
                        'host-programme-function-day-${day.month}-${day.day}',
                      ),
                      variant: CatchChoiceTileVariant.day,
                      contractExemption: 'One of the program days.',
                      title: AppTimeFormatters.shortWeekday(day),
                      subtitle: '${day.day}',
                      selected: day == _day,
                      onTap: () => setState(() => _day = day),
                    ),
                ],
              ),
            ],
          ),
          CatchSection(
            children: [
              // Merged, so a screen reader hears each time and opens its
              // picker from the one control.
              CatchFieldLanes.paired(
                values: [start, end],
                children: [
                  MergeSemantics(
                    child: CatchField.input(
                      key: const ValueKey<String>(
                        'host-programme-function-starts',
                      ),
                      copy: copy,
                      title: l10n.hostProgramFunctionStarts,
                      contractExemption: _timeExemption,
                      initialValue: start,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(
                        _pick(
                          title: l10n.hostProgramFunctionStarts,
                          from: _start,
                          onPicked: _moveStart,
                        ),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: CatchField.input(
                      key: const ValueKey<String>(
                        'host-programme-function-ends',
                      ),
                      copy: copy,
                      title: l10n.hostProgramFunctionEnds,
                      contractExemption: _timeExemption,
                      initialValue: end,
                      inputMode: CatchTextInputMode.readOnlyWithoutSelection,
                      onTap: () => unawaited(
                        _pick(
                          title: l10n.hostProgramFunctionEnds,
                          from: _end,
                          onPicked: (time) => _end = time,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              CatchTextField(
                key: const ValueKey<String>('host-programme-function-wear'),
                field: _FunctionField.wear,
                label: l10n.hostProgramFunctionWearTitle,
                optional: true,
                value: _wear,
                onChanged: (value) => setState(() => _wear = value),
              ),
              CatchTextField.paragraph(
                key: const ValueKey<String>('host-programme-function-note'),
                field: _FunctionField.guestNote,
                label: l10n.hostProgramFunctionGuestNote,
                help: l10n.hostProgramFunctionGuestNoteHelp,
                optional: true,
                lines: 2,
                value: _guestNote,
                onChanged: (value) => setState(() => _guestNote = value),
              ),
            ],
          ),
          CatchSection(
            children: [
              CatchSettingRow(
                key: const ValueKey<String>('host-programme-function-check-in'),
                title: l10n.hostProgramFunctionCheckIn,
                contract: CatchContractConstraints
                    .upsertProgramFunctionCallablePayloadCheckInEnabled,
                value: _checkIn,
                onChanged: (value) => setState(() => _checkIn = value),
              ),
            ],
          ),
        ],
        title: widget.function == null
            ? l10n.hostProgramAddFunction
            : l10n.hostProgramFunctionEditTitle,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-function-save'),
          label: l10n.hostProgramSave,
          onPressed: ready
              ? () => Navigator.of(context).pop(
                  HostProgramFunctionDraft(
                    name: _name.trim(),
                    venue: _venue.trim(),
                    startsAt: _startsAt,
                    endsAt: endsAt,
                    details: ProgramFunctionDetails(
                      venuePin: _pin,
                      dressCode: _given(_wear),
                      instructions: _given(_guestNote),
                      checkInEnabled: _checkIn,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
