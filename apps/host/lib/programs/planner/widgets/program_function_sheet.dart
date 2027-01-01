import 'dart:async';

import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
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

/// Adds or edits a function: its name, venue, day and times, and what guests
/// are told about it. A new one takes a ready-made name or the planner's own.
/// The day is one of the program's days, and the times come from the time picker.
/// An end at or before the start is the next morning, as a late reception's
/// is. [onSave] writes it while the sheet stays open.
class HostProgramFunctionSheet extends StatefulWidget {
  const HostProgramFunctionSheet({
    super.key,
    required this.program,
    required this.onSave,
    this.function,
    this.onPickVenue,
  });

  final OrganizerProgramSettings program;

  /// Opens the map; null leaves the map row out.
  final HostProgramVenuePicker? onPickVenue;

  /// The function being edited; null adds one.
  final OrganizerFunctionDetail? function;

  /// Saves what the sheet holds, and answers null or why it failed.
  final Future<String?> Function(HostProgramFunctionDraft draft) onSave;

  @override
  State<HostProgramFunctionSheet> createState() =>
      _HostProgramFunctionSheetState();
}

class _HostProgramFunctionSheetState extends State<HostProgramFunctionSheet>
    with HostProgramSheetSaving {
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final endsAt = _endsAt;
    final ready =
        _given(_name) != null && _given(_venue) != null && _start != _end;
    final pin = _pin;
    final onPickVenue = widget.onPickVenue;
    return CatchFormScope(
      limits: _functionLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              if (widget.function == null)
                CatchChoiceField<HostProgramFunctionChoice>(
                  key: const ValueKey<String>('host-programme-function-choice'),
                  label: l10n.hostProgramFunctionName,
                  value: _choice,
                  options: [
                    for (final choice in HostProgramFunctionChoice.of(
                      widget.program.kind,
                    ))
                      CatchSelectionMenuItem(
                        value: choice,
                        label: choice.label(l10n),
                      ),
                  ],
                  onChanged: (choice) {
                    if (choice != null) _choose(choice);
                  },
                ),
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
              CatchChoiceField<DateTime>(
                key: const ValueKey<String>('host-programme-function-day'),
                label: l10n.hostProgramFunctionDay,
                value: _day,
                options: [
                  for (final day in _days)
                    CatchSelectionMenuItem(
                      value: day,
                      label: AppTimeFormatters.weekdayDayMonth(day),
                    ),
                ],
                onChanged: (day) => setState(() => _day = day!),
              ),
              CatchFieldLanes.paired(
                values: [
                  AppTimeFormatters.time(_startsAt),
                  AppTimeFormatters.time(endsAt),
                ],
                children: [
                  CatchTimeField(
                    key: const ValueKey<String>(
                      'host-programme-function-starts',
                    ),
                    label: l10n.hostProgramFunctionStarts,
                    value: _start,
                    onChanged: (time) => setState(() {
                      _timesPicked = true;
                      _moveStart(time!);
                    }),
                  ),
                  CatchTimeField(
                    key: const ValueKey<String>('host-programme-function-ends'),
                    label: l10n.hostProgramFunctionEnds,
                    value: _end,
                    // An end past midnight names its day.
                    help: endsAt.day == _day.day
                        ? null
                        : AppTimeFormatters.weekdayDayMonth(endsAt),
                    onChanged: (time) => setState(() {
                      _timesPicked = true;
                      _end = time!;
                    }),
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
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-function-save'),
          label: l10n.hostProgramSave,
          loading: saving,
          onPressed: ready
              ? () {
                  final draft = HostProgramFunctionDraft(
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
                  );
                  unawaited(save(draft, () => widget.onSave(draft)));
                }
              : null,
        ),
      ),
    );
  }
}
