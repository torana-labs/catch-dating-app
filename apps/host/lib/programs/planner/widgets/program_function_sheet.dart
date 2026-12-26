import 'dart:async';
import 'dart:math' as math;

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the function sheet saves: `upsertProgramFunction`'s name, venue
/// and times.
@immutable
class HostProgramFunctionDraft {
  const HostProgramFunctionDraft({
    required this.name,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
  });

  final String name;
  final String venue;
  final DateTime startsAt;
  final DateTime endsAt;
}

const _timeExemption =
    'Shows the picked time; the time picker sets it, not typing.';

/// Adds or edits a function: its name, venue, day and times. The day is one
/// of the program's days, and the times come from the time picker. An end at
/// or before the start is the next morning, as a late reception's is.
class HostProgramFunctionSheet extends StatefulWidget {
  const HostProgramFunctionSheet({
    super.key,
    required this.program,
    this.function,
  });

  final OrganizerProgramSettings program;

  /// The function being edited; null adds one.
  final OrganizerFunctionDetail? function;

  @override
  State<HostProgramFunctionSheet> createState() =>
      _HostProgramFunctionSheetState();
}

class _HostProgramFunctionSheetState extends State<HostProgramFunctionSheet> {
  late String _name = widget.function?.name ?? '';
  late String _venue = widget.function?.venueName ?? '';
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
    final first = _dayOf(widget.program.startsAt);
    final last = _dayOf(widget.program.endsAt);
    final days = <DateTime>[];
    for (
      var day = first;
      !day.isAfter(last);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      days.add(day);
    }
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
    if (picked != null && mounted) setState(() => onPicked(picked));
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
        _name.trim().isNotEmpty && _venue.trim().isNotEmpty && _start != _end;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return CatchSheet.standard(
      title: widget.function == null
          ? l10n.hostProgramAddFunction
          : l10n.hostProgramFunctionEditTitle,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-function-save'),
        label: l10n.hostProgramSave,
        role: CatchButtonEmphasis.commit,
        onPressed: ready
            ? () => Navigator.of(context).pop(
                HostProgramFunctionDraft(
                  name: _name.trim(),
                  venue: _venue.trim(),
                  startsAt: _startsAt,
                  endsAt: endsAt,
                ),
              )
            : null,
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-programme-function-name'),
              copy: copy,
              title: l10n.hostProgramFunctionName,
              contractExemption: 'Function name the planner types.',
              initialValue: _name,
              placeholder: l10n.hostProgramFunctionNamePlaceholder,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              onChanged: (value) => setState(() => _name = value),
            ),
          ),
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-programme-function-venue'),
              copy: copy,
              title: l10n.hostProgramFunctionVenue,
              contractExemption: 'Function venue the planner types.',
              initialValue: _venue,
              leading: CatchIcon(CatchIcons.location),
              maxLength: 120,
              onChanged: (value) => setState(() => _venue = value),
            ),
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
        ],
      ),
    );
  }
}
