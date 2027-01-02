import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One moment, picked as its day and its time. Where every moment it allows
/// is on one day, it asks for the time alone.
class HostDayTimeField extends StatelessWidget with CatchOutlinedField {
  const HostDayTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.opensOn,
    required this.onChanged,
    this.optional = false,
    this.help,
    this.error,
  });

  /// A moment in milliseconds while an event runs, [from] now [until] its end.
  /// It is locked once the event is over.
  HostDayTimeField.running({
    super.key,
    required this.label,
    required int? at,
    required int from,
    required int until,
    required int opensOn,
    required ValueChanged<int?>? onChanged,
    this.optional = false,
    this.help,
    this.error,
  }) : value = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
       first = DateTime.fromMillisecondsSinceEpoch(from),
       last = DateTime.fromMillisecondsSinceEpoch(until),
       opensOn = DateTime.fromMillisecondsSinceEpoch(
         until > from ? opensOn.clamp(from, until) : until,
       ),
       onChanged = onChanged == null || until <= from
           ? null
           : ((moment) => onChanged(moment?.millisecondsSinceEpoch));

  final String label;
  final DateTime? value;
  final DateTime first;
  final DateTime last;

  /// Where an empty field starts. A day picked first gets its time.
  final DateTime opensOn;

  /// Hears null only when an [optional] moment is taken out.
  final ValueChanged<DateTime?>? onChanged;
  final bool optional;

  /// Under a field of full width; a day beside its time has no room for it.
  final String? help;
  final String? error;

  /// The time stays as picked, and the form says when it can't be used. A
  /// new day keeps it inside what is allowed, because nobody picked it there.
  void _pick({DateTime? day, TimeOfDay? time}) {
    final from = value ?? opensOn;
    final date = day ?? from;
    final clock = time ?? TimeOfDay.fromDateTime(from);
    final picked = DateTime(
      date.year,
      date.month,
      date.day,
      clock.hour,
      clock.minute,
    );
    onChanged!(
      day == null
          ? picked
          : picked.isBefore(first)
          ? first
          : picked.isAfter(last)
          ? last
          : picked,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final onChanged = this.onChanged;
    final time = value == null ? null : TimeOfDay.fromDateTime(value);
    if (DateUtils.isSameDay(first, last) &&
        (value == null || DateUtils.isSameDay(value, first))) {
      return CatchTimeField(
        label: label,
        value: time,
        opensOn: TimeOfDay.fromDateTime(opensOn),
        optional: optional,
        help: help,
        error: error,
        onChanged: onChanged == null
            ? null
            : (time) => time == null ? onChanged(null) : _pick(time: time),
      );
    }
    final day = CatchDateField(
      label: label,
      value: value,
      first: DateUtils.dateOnly(first),
      last: DateUtils.dateOnly(last),
      opensOn: opensOn,
      optional: optional,
      help: value == null ? help : null,
      error: error,
      onChanged: onChanged == null
          ? null
          : (day) => day == null ? onChanged(null) : _pick(day: day),
    );
    if (time == null) return day;
    return CatchFieldLanes.paired(
      values: [
        CatchCopyScope.of(context).date(value!, weekday: true),
        MaterialLocalizations.of(context).formatTimeOfDay(time),
      ],
      children: [
        day,
        CatchTimeField(
          label: context.l10n.hostDayTimeAt,
          value: time,
          onChanged: onChanged == null ? null : (time) => _pick(time: time!),
        ),
      ],
    );
  }
}
