import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where an event row sits in the Events tab: tonight, coming, or over.
enum HostEventsRowKind { tonight, coming, past }

/// One host event as a system list row: the day-and-date tile in the format
/// tint, the start time with places booked (tonight with how many wait, once
/// over how many came), the booked meter and, at the end, only what the line
/// leaves out: how many places are left, Full or Cancelled. It draws nothing
/// of its own.
class HostEventsEventRow extends StatelessWidget {
  const HostEventsEventRow({
    super.key,
    required this.event,
    required this.kind,
    this.onTap,
  });

  final Event event;
  final HostEventsRowKind kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = event.localStartTime;
    final booked = event.signedUpCount;
    final capacity = event.capacityLimit;
    final counted = capacity > 0;
    final cancelled = event.status == EventLifecycleStatus.cancelled;
    final time = EventFormatters.time(start);
    final came = event.attendedCount;
    final meta = switch (kind) {
      HostEventsRowKind.past when !cancelled =>
        booked >= came && booked > 0
            ? l10n.hostEventsRowMetaCame(time: time, came: came, booked: booked)
            : l10n.hostEventsRowMetaCameAll(time: time, came: came),
      _ when !counted => time,
      HostEventsRowKind.tonight when event.waitlistCount > 0 =>
        l10n.hostEventsRowMetaWaiting(
          time: time,
          booked: booked,
          waiting: event.waitlistCount,
        ),
      _ => l10n.hostEventsRowMeta(
        time: time,
        booked: booked,
        capacity: capacity,
      ),
    };
    final status = switch (kind) {
      _ when cancelled => l10n.hostEventsRowWasCancelled,
      HostEventsRowKind.coming when counted && event.isFull =>
        l10n.hostEventsRowFull,
      HostEventsRowKind.coming when counted => l10n.hostEventsRowLeft(
        count: event.spotsRemaining,
      ),
      _ => null,
    };
    return CatchEventRow(
      title: event.title,
      onTap: onTap,
      date: CatchIndexRowDate(
        day: EventFormatters.shortWeekday(start),
        date: '${start.day}',
        format: catchFormatForActivity(event.activityKind),
      ),
      support: meta,
      meter: !counted || kind == HostEventsRowKind.past || cancelled
          ? null
          : CatchIndexRowProgress(
              value: booked.clamp(0, capacity),
              max: capacity,
              label: l10n.hostEventsBooked,
            ),
      status: status,
      statusTone: cancelled
          ? CatchIndexRowTone.danger
          : kind == HostEventsRowKind.coming && counted && event.isFull
          ? CatchIndexRowTone.success
          : CatchIndexRowTone.neutral,
    );
  }
}
