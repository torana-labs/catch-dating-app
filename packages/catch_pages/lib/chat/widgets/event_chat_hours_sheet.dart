import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// When an event's chat opens by itself and when it closes.
typedef EventChatHours = ({DateTime opensAt, DateTime closesAt});

/// Where a host sets the hours of an event's chat. It starts with the hours
/// the chat has and closes with new ones that can be used.
class EventChatHoursSheet extends StatefulWidget {
  const EventChatHoursSheet({super.key, required this.access});

  final EventChatAccess access;

  @override
  State<EventChatHoursSheet> createState() => _EventChatHoursSheetState();
}

class _EventChatHoursSheetState extends State<EventChatHoursSheet> {
  late DateTime? _openDay = _fromNow(widget.access.opensAtMillis);
  late DateTime? _closeDay = _fromNow(widget.access.closesAtMillis);
  late TimeOfDay? _openTime = _timeOf(_openDay);
  late TimeOfDay? _closeTime = _timeOf(_closeDay);
  bool _refused = false;

  static DateTime? _fromNow(int? millis) {
    if (millis == null) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(millis);
    return at.isAfter(DateTime.now()) ? at : null;
  }

  static TimeOfDay? _timeOf(DateTime? at) =>
      at == null ? null : TimeOfDay.fromDateTime(at);

  static DateTime? _at(DateTime? day, TimeOfDay? time) =>
      day == null || time == null
      ? null
      : DateTime(day.year, day.month, day.day, time.hour, time.minute);

  void _set(VoidCallback change) => setState(() {
    change();
    _refused = false;
  });

  void _save() {
    final opensAt = _at(_openDay, _openTime);
    final closesAt = _at(_closeDay, _closeTime);
    if (opensAt == null ||
        closesAt == null ||
        !opensAt.isAfter(DateTime.now()) ||
        !closesAt.isAfter(opensAt)) {
      setState(() => _refused = true);
      return;
    }
    Navigator.of(context).pop((opensAt: opensAt, closesAt: closesAt));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final now = DateTime.now();
    final last = now.add(const Duration(days: 365));
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchDateField(
              key: const ValueKey<String>('event-chat-opens-day'),
              label: l.eventChatOpensDay,
              value: _openDay,
              opensOn: now.add(const Duration(days: 1)),
              first: now,
              last: last,
              onChanged: (day) => _set(() => _openDay = day),
            ),
            CatchTimeField(
              key: const ValueKey<String>('event-chat-opens-time'),
              label: l.eventChatOpensTime,
              value: _openTime,
              onChanged: (time) => _set(() => _openTime = time),
            ),
            CatchDateField(
              key: const ValueKey<String>('event-chat-closes-day'),
              label: l.eventChatClosesDay,
              value: _closeDay,
              opensOn: _openDay,
              first: _openDay ?? now,
              last: last,
              onChanged: (day) => _set(() => _closeDay = day),
            ),
            CatchTimeField(
              key: const ValueKey<String>('event-chat-closes-time'),
              label: l.eventChatClosesTime,
              value: _closeTime,
              onChanged: (time) => _set(() => _closeTime = time),
            ),
          ],
        ),
      ],
      title: l.eventChatSchedule,
      error: _refused ? l.eventChatInvalidSchedule : null,
      primary: CatchDockAction(label: l.eventChatSaveHours, onPressed: _save),
    );
  }
}
