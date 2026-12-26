import 'dart:async';
import 'dart:math' as math;

import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_l10n/l10n.dart';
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

const _venueMaxLength = 120;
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
  late final _name = TextEditingController(text: widget.function?.name);
  late final _venue = TextEditingController(text: widget.function?.venueName);
  late final _wear = TextEditingController(text: widget.function?.dressCode);
  late final _guestNote = TextEditingController(
    text: widget.function?.instructions,
  );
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

  @override
  void dispose() {
    _name.dispose();
    _venue.dispose();
    _wear.dispose();
    _guestNote.dispose();
    super.dispose();
  }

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
        _name.clear();
        return;
      }
      _name.text = choice.label(context.l10n);
      if (_timesPicked) return;
      _start = TimeOfDay(hour: choice.startHour, minute: 0);
      _end = TimeOfDay(hour: (choice.startHour + choice.hours) % 24, minute: 0);
    });
  }

  Future<void> _pickVenue(HostProgramVenuePicker pick) async {
    final label = _venue.text.trim();
    final pin = await pick(current: _pin, label: label.isEmpty ? null : label);
    if (pin == null || !mounted) return;
    setState(() {
      _pin = pin;
      _venue.text = pin.name.characters.take(_venueMaxLength).toString();
    });
  }

  static String? _textOf(TextEditingController controller) {
    final text = controller.text.trim();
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
        _textOf(_name) != null && _textOf(_venue) != null && _start != _end;
    final pin = _pin;
    final onPickVenue = widget.onPickVenue;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return CatchSheet.standard(
      title: widget.function == null
          ? l10n.hostProgramAddFunction
          : l10n.hostProgramFunctionEditTitle,
      pinFooter: true,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-function-save'),
        label: l10n.hostProgramSave,
        role: CatchButtonEmphasis.commit,
        onPressed: ready
            ? () => Navigator.of(context).pop(
                HostProgramFunctionDraft(
                  name: _name.text.trim(),
                  venue: _venue.text.trim(),
                  startsAt: _startsAt,
                  endsAt: endsAt,
                  details: ProgramFunctionDetails(
                    venuePin: _pin,
                    dressCode: _textOf(_wear),
                    instructions: _textOf(_guestNote),
                    checkInEnabled: _checkIn,
                  ),
                ),
              )
            : null,
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          if (widget.function == null)
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                CatchText(
                  l10n.hostProgramFunctionName,
                  variant: CatchTextVariant.labelAction,
                ),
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
          if (widget.function != null ||
              _choice == HostProgramFunctionChoice.other)
            CatchFieldLanes.single(
              child: CatchField.input(
                key: const ValueKey<String>('host-programme-function-name'),
                copy: copy,
                title: l10n.hostProgramFunctionOwnName,
                contractExemption: 'Function name the planner types.',
                controller: _name,
                maxLength: 80,
                autofocus: widget.function == null,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
            ),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-programme-function-venue'),
              copy: copy,
              title: l10n.hostProgramFunctionVenue,
              contractExemption: 'Function venue the planner types.',
              controller: _venue,
              leading: CatchIcon(CatchIcons.location),
              maxLength: _venueMaxLength,
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (onPickVenue != null)
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-function-map'),
              icon: CatchIcons.map,
              title: l10n.hostProgramFunctionMap,
              subtitle: pin == null
                  ? l10n.hostProgramFunctionMapEmpty
                  : pin.address ?? pin.name,
              end: const CatchRowEnd.opens(),
              onTap: () => unawaited(_pickVenue(onPickVenue)),
            ),
          if (pin != null)
            CatchButton(
              key: const ValueKey<String>('host-programme-function-map-remove'),
              label: l10n.hostProgramFunctionMapRemove,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: () => setState(() => _pin = null),
            ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.hostProgramFunctionDay,
                variant: CatchTextVariant.labelAction,
              ),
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
          // Merged, so a screen reader hears each time and opens its picker
          // from the one control.
          CatchFieldLanes.paired(
            values: [start, end],
            children: [
              MergeSemantics(
                child: CatchField.input(
                  key: const ValueKey<String>('host-programme-function-starts'),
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
                  key: const ValueKey<String>('host-programme-function-ends'),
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
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-programme-function-wear'),
              copy: copy,
              title: l10n.hostProgramFunctionWearTitle,
              contract: CatchContractConstraints
                  .upsertProgramFunctionCallablePayloadDressCode,
              labelMode: CatchFieldLabelTextMode.optional,
              controller: _wear,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-programme-function-note'),
              copy: copy,
              title: l10n.hostProgramFunctionGuestNote,
              contract: CatchContractConstraints
                  .upsertProgramFunctionCallablePayloadInstructions,
              labelMode: CatchFieldLabelTextMode.optional,
              helperText: l10n.hostProgramFunctionGuestNoteHelp,
              controller: _guestNote,
              minLines: 2,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          CatchSection(
            children: [
              CatchField.toggle(
                key: const ValueKey<String>('host-programme-function-check-in'),
                copy: copy,
                title: l10n.hostProgramFunctionCheckIn,
                titleMaxLines: 2,
                contract: CatchContractConstraints
                    .upsertProgramFunctionCallablePayloadCheckInEnabled,
                value: _checkIn,
                onChanged: (value) => setState(() => _checkIn = value),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
