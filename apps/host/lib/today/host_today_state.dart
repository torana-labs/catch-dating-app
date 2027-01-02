import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_ui/catch_ui.dart' show CatchSkeleton;
import 'package:flutter/foundation.dart';

/// Where Today is: still reading the events, showing tonight, showing the
/// day with nothing to feature, or unable to read the events.
enum HostTodayStatus { loading, content, empty, error }

/// The buttons under the poster.
enum HostTodayAction { openDoor, messageGuests, liveConsole }

/// The event Today features: live now, else the next one within the week.
@immutable
class HostTodayTonight {
  const HostTodayTonight({
    required this.event,
    required this.isLive,
    this.newFaces,
  });

  final Event event;
  final bool isLive;

  /// Booked guests with no earlier event with this organizer; null until
  /// the roster view has counted them.
  final int? newFaces;
}

/// Where the requests queue opens: the first person of [kind] waiting on
/// [eventId].
@immutable
class HostTodayRequestFocus {
  const HostTodayRequestFocus({required this.eventId, required this.kind});

  final String eventId;
  final HostRequestKind kind;

  @override
  bool operator ==(Object other) =>
      other is HostTodayRequestFocus &&
      other.eventId == eventId &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(eventId, kind);
}

/// The people of one kind waiting on one coming event that no attention
/// item covers yet, so Needs you still lists them.
@immutable
class HostTodayRequestGroup {
  const HostTodayRequestGroup({
    required this.focus,
    required this.eventName,
    required this.eventStart,
    required this.count,
  });

  final HostTodayRequestFocus focus;
  final String eventName;
  final DateTime eventStart;
  final int count;
}

/// What the host's own AI agents ask them to approve: the newest request in
/// the server's words, and how many wait.
@immutable
class HostTodayAgentApprovals {
  const HostTodayAgentApprovals({required this.headline, required this.count});

  final String headline;
  final int count;
}

/// The refunds the organizer's owner still makes by hand.
@immutable
class HostTodayRefunds {
  const HostTodayRefunds({
    required this.count,
    required this.amounts,
    required this.dueSince,
  });

  final int count;

  /// The total in each currency, in minor units, by currency code.
  final Map<String, int> amounts;

  /// When the oldest became due.
  final DateTime dueSince;
}

/// The open attention items, most urgent first, and everyone waiting across
/// the organizer's coming events.
@immutable
class HostTodayNeedsYou {
  const HostTodayNeedsYou({
    this.refunds,
    this.agentApprovals,
    this.items = const <HostAttentionItem>[],
    this.requests = const <HostRequest>[],
    this.requestGroups = const <HostTodayRequestGroup>[],
    this.requestsComplete = true,
    this.dueBeforeDoors = 0,
    this.checking = false,
    this.failed = false,
  });

  /// Null when no guest waits for a refund the reader makes by hand. A
  /// guest's money comes before everything else.
  final HostTodayRefunds? refunds;

  /// Null when no agent waits for an answer. They run out after a day, so
  /// they come before [items].
  final HostTodayAgentApprovals? agentApprovals;
  final List<HostAttentionItem> items;

  /// Everyone waiting across the coming events (join requests and
  /// waitlists), soonest event first, leaving out anyone with a block either
  /// way with the host.
  final List<HostRequest> requests;

  /// Waiting people at events no join request or waitlist attention item
  /// covers, soonest event first, after [items].
  final List<HostTodayRequestGroup> requestGroups;

  /// False when the bounded requests read left people out.
  final bool requestsComplete;

  /// Items due before the featured event starts.
  final int dueBeforeDoors;

  /// A source has not reported yet or reported only part of its work, so an
  /// empty list is not an all-clear.
  final bool checking;

  /// The attention queue or the requests could not be read.
  final bool failed;

  /// This work with [refunds] on top; [checking] while they are being read.
  HostTodayNeedsYou withRefunds(
    HostTodayRefunds? refunds, {
    required bool checking,
  }) => HostTodayNeedsYou(
    refunds: refunds,
    agentApprovals: agentApprovals,
    items: items,
    requests: requests,
    requestGroups: requestGroups,
    requestsComplete: requestsComplete,
    dueBeforeDoors: dueBeforeDoors,
    checking: this.checking || checking,
    failed: failed,
  );

  /// This work with [approvals] added; [checking] while they are being read.
  HostTodayNeedsYou withAgentApprovals(
    HostTodayAgentApprovals? approvals, {
    required bool checking,
  }) => HostTodayNeedsYou(
    refunds: refunds,
    agentApprovals: approvals,
    items: items,
    requests: requests,
    requestGroups: requestGroups,
    requestsComplete: requestsComplete,
    dueBeforeDoors: dueBeforeDoors,
    checking: this.checking || checking,
    failed: failed,
  );

  /// Everyone waiting for a decision on an application, in the list's order.
  List<HostAttentionItem> get applications => [
    for (final item in items)
      if (item.kind == HostAttentionKind.applicationReview) item,
  ];

  /// Where [item] opens the requests queue: a join request or waitlist item
  /// whose event has someone of that kind waiting. Null for any other item,
  /// which goes to its own destination.
  HostTodayRequestFocus? requestFocusOf(HostAttentionItem item) {
    final kind = hostTodayRequestKindOf(item.kind);
    final eventId = item.eventId ?? item.destination.eventId;
    if (kind == null || eventId == null) return null;
    final waiting = requests.any(
      (row) => row.eventId == eventId && row.kind == kind,
    );
    return waiting ? HostTodayRequestFocus(eventId: eventId, kind: kind) : null;
  }
}

/// The requests kind an attention kind reviews, if any.
HostRequestKind? hostTodayRequestKindOf(HostAttentionKind kind) =>
    switch (kind) {
      HostAttentionKind.eventJoinRequestReview => HostRequestKind.request,
      HostAttentionKind.eventWaitlistReview => HostRequestKind.waitlist,
      _ => null,
    };

/// The figures under Last 30 days.
enum HostTodayStatKind { bookings, ticketSales, cameBack, followers }

@immutable
class HostTodayStat {
  const HostTodayStat({
    required this.kind,
    required this.value,
    this.previousValue,
    this.currencyCode,
    this.figure,
  });

  final HostTodayStatKind kind;
  final num value;

  /// The same figure for the thirty days before, for the change note.
  final num? previousValue;

  /// Set for money in minor units.
  final String? currencyCode;

  /// How the value reads, when not a plain count or money.
  final HostAnalyticsFigure? figure;
}

Event _sampleEvent(String id) => Event(
  id: id,
  organizerId: 'loading',
  name: CatchSkeleton.sampleRecordTitle,
  startTime: DateTime(2026, 1, 2, 19),
  endTime: DateTime(2026, 1, 2, 21),
  meetingPoint: CatchSkeleton.sampleLocationText,
  distanceKm: 0,
  pace: PaceLevel.easy,
  capacityLimit: 20,
  description: '',
  priceInPaise: 0,
);

/// Everything the Today body shows, as plain values.
@immutable
class HostTodayState {
  const HostTodayState({
    required this.status,
    this.tonight,
    this.needsYou = const HostTodayNeedsYou(),
    this.thisWeek = const <Event>[],
    this.lastThirtyDays = const <HostTodayStat>[],
    this.statsPending = false,
    this.statsFailed = false,
    this.error,
    this.stackTrace,
  });

  const HostTodayState.loading() : this(status: HostTodayStatus.loading);

  /// What the page's outlines are drawn from while it loads.
  static final sample = HostTodayState(
    status: HostTodayStatus.content,
    tonight: HostTodayTonight(event: _sampleEvent('tonight'), isLive: false),
    thisWeek: [_sampleEvent('next'), _sampleEvent('later')],
    needsYou: HostTodayNeedsYou(
      requestGroups: [
        for (var index = 0; index < 2; index += 1)
          HostTodayRequestGroup(
            focus: HostTodayRequestFocus(
              eventId: 'loading-$index',
              kind: HostRequestKind.request,
            ),
            eventName: CatchSkeleton.sampleRecordTitle,
            eventStart: DateTime(2026),
            count: 2,
          ),
      ],
    ),
    lastThirtyDays: const [
      HostTodayStat(kind: HostTodayStatKind.bookings, value: 10),
      HostTodayStat(kind: HostTodayStatKind.cameBack, value: 10),
    ],
  );

  final HostTodayStatus status;
  final HostTodayTonight? tonight;
  final HostTodayNeedsYou needsYou;

  /// The other events starting in the next seven days, soonest first.
  final List<Event> thisWeek;
  final List<HostTodayStat> lastThirtyDays;

  /// The thirty-day report is still being read.
  final bool statsPending;

  /// The thirty-day report could not be read.
  final bool statsFailed;
  final Object? error;
  final StackTrace? stackTrace;

  HostTodayState withNeedsYou(HostTodayNeedsYou needsYou) => HostTodayState(
    status: status,
    tonight: tonight,
    needsYou: needsYou,
    thisWeek: thisWeek,
    lastThirtyDays: lastThirtyDays,
    statsPending: statsPending,
    statsFailed: statsFailed,
    error: error,
    stackTrace: stackTrace,
  );

  /// The buttons under the poster: the door, the live console once the
  /// event is under way, and messages; with nothing to feature, none.
  List<HostTodayAction> get actions => switch (tonight) {
    null => const [],
    HostTodayTonight(isLive: true) => const [
      HostTodayAction.openDoor,
      HostTodayAction.liveConsole,
      HostTodayAction.messageGuests,
    ],
    _ => const [HostTodayAction.openDoor, HostTodayAction.messageGuests],
  };
}
