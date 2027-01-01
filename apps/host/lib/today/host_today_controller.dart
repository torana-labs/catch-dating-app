import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/data/host_attention_repository.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_today_controller.g.dart';

/// Which organizer Today is for, who is looking, and the minute it is.
@immutable
class HostTodayRequest {
  HostTodayRequest({
    required this.organizerId,
    required this.accountId,
    required DateTime now,
    this.cityName,
  }) : now = DateTime(now.year, now.month, now.day, now.hour, now.minute);

  final String organizerId;
  final String accountId;

  /// The screen's clock, to the minute: it moves events between upcoming,
  /// live and over without a new read.
  final DateTime now;

  /// The organizer's city: the report's fallback timezone and its currency.
  final String? cityName;

  ActiveOrganizerEventsQuery get eventsQuery =>
      ActiveOrganizerEventsQuery(organizerId: organizerId, day: now);

  @override
  bool operator ==(Object other) =>
      other is HostTodayRequest &&
      other.organizerId == organizerId &&
      other.accountId == accountId &&
      other.now == now &&
      other.cityName == cityName;

  @override
  int get hashCode => Object.hash(organizerId, accountId, now, cityName);
}

/// Device-local attendance writes still waiting to reach the server, read
/// once each time Today opens.
@riverpod
Future<HostAttendanceOutboxSummary> hostTodayAttendanceOutbox(
  Ref ref,
  String accountId,
) => ref
    .read(hostAttendanceOutboxProvider)
    .loadAll(accountId: accountId, now: ref.read(appClockProvider).now());

/// Today, composed from its read owners: the organizer's events, the
/// attention queue, everyone waiting across the coming events
/// (`hostEventRequestViews`) and the roster of the featured event are
/// listeners, the thirty-day report is the cached host-reports read, and the
/// local attendance outbox joins the attention queue. The screen adds what
/// isn't about an event ([HostTodayState.withTodos]). Nothing here
/// invalidates a read after a write.
@riverpod
HostTodayState hostTodayController(Ref ref, HostTodayRequest request) {
  final now = request.now;
  final eventsValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchActiveEventsForOrganizerProvider(request.eventsQuery)),
  );
  final events = eventsValue.value;
  if (events == null) {
    return switch (eventsValue) {
      CatchAsyncState(:final error?, :final stackTrace) => HostTodayState(
        status: HostTodayStatus.error,
        error: error,
        stackTrace: stackTrace,
      ),
      _ => const HostTodayState.loading(),
    };
  }

  final active =
      events
          .where((event) => !event.isCancelled && event.endTime.isAfter(now))
          .toList()
        ..sort((a, b) {
          final aLive = _isLive(a, now);
          if (aLive != _isLive(b, now)) return aLive ? -1 : 1;
          return a.startTime.compareTo(b.startTime);
        });
  final weekEnd = now.add(hostTodayOperationsHorizon);
  final featured = active
      .where((event) => !event.startTime.isAfter(weekEnd))
      .firstOrNull;
  final stats = _stats(ref, request);

  return HostTodayState(
    status: featured == null ? HostTodayStatus.empty : HostTodayStatus.content,
    tonight: featured == null ? null : _tonight(ref, featured, now),
    needsYou: _needsYou(ref, request, active, featured),
    thisWeek: List<Event>.unmodifiable(
      active.where(
        (event) =>
            !identical(event, featured) && !event.startTime.isAfter(weekEnd),
      ),
    ),
    lastThirtyDays: stats ?? const <HostTodayStat>[],
    statsPending: stats == null,
  );
}

/// The command that starts Today's reads again.
@riverpod
HostTodayReadActions hostTodayReadActions(Ref ref) => HostTodayReadActions(ref);

/// Starts Today's reads again after one failed.
class HostTodayReadActions {
  HostTodayReadActions(this._ref);

  final Ref _ref;

  /// Starts again the reads behind what failed: the events listener for a
  /// screen error, the attention and requests listeners when they ended in
  /// an error, and the outbox read. A healthy listener is left alone.
  void retryHostTodayReads(HostTodayRequest request) {
    _ref.invalidate(watchActiveEventsForOrganizerProvider(request.eventsQuery));
    if (_ref
        .read(hostAttentionProjectionProvider(request.organizerId))
        .hasError) {
      _ref.invalidate(hostAttentionProjectionProvider(request.organizerId));
    }
    if (_ref
        .read(hostOrganizerRequestsProvider(request.organizerId))
        .hasError) {
      _ref.invalidate(hostOrganizerRequestsProvider(request.organizerId));
    }
    _ref.invalidate(hostTodayAttendanceOutboxProvider(request.accountId));
  }
}

bool _isLive(Event event, DateTime now) =>
    !event.startTime.isAfter(now) && event.endTime.isAfter(now);

HostTodayTonight _tonight(Ref ref, Event event, DateTime now) {
  final roster = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventRosterInsightsProvider(event.id)),
  ).value;
  return HostTodayTonight(
    event: event,
    isLive: _isLive(event, now),
    newFaces: roster?.firstTimeCount,
  );
}

HostTodayNeedsYou _needsYou(
  Ref ref,
  HostTodayRequest request,
  List<Event> active,
  Event? featured,
) {
  final attention = catchAsyncStateFromAsyncValue(
    ref.watch(hostAttentionProjectionProvider(request.organizerId)),
  );
  final outbox = catchAsyncStateFromAsyncValue(
    ref.watch(hostTodayAttendanceOutboxProvider(request.accountId)),
  );
  final projection = attention.value;
  final requests = catchAsyncStateFromAsyncValue(
    ref.watch(hostOrganizerRequestsProvider(request.organizerId)),
  );
  final waiting = requests.value;
  // Rebuild from the original sources, never from an already merged list.
  // Setting up payments comes with [HostTodos], for those who see money.
  final listed = [
    for (final item in projection?.items ?? const <HostAttentionItem>[])
      if (item.kind != HostAttentionKind.payoutSetup) item,
  ];
  final items = <HostAttentionItem>[
    ...listed,
    ...hostTodayWaitingItems(waiting?.rows ?? const <HostRequest>[], listed),
    if (outbox.value case final summary?)
      ..._attendanceItems(
        summary,
        activeEvents: active,
        accountId: request.accountId,
        now: request.now,
      ),
  ]..sort(compareHostAttentionItems);
  final doors = featured?.startTime;
  return HostTodayNeedsYou(
    items: List<HostAttentionItem>.unmodifiable(items),
    requests: waiting?.rows ?? const <HostRequest>[],
    requestsComplete: waiting?.complete ?? true,
    dueBeforeDoors: doors == null || !doors.isAfter(request.now)
        ? 0
        : items.where((item) => item.dueAt.isBefore(doors)).length,
    checking:
        projection == null ||
        !projection.isComplete ||
        outbox.isLoading ||
        (waiting == null && !requests.hasError),
    failed:
        (attention.hasError && projection == null) ||
        outbox.hasError ||
        (requests.hasError && waiting == null),
  );
}

/// The waiting people no join request or waitlist item in [listed] covers, as
/// the same items the server makes: one for each event and kind. The server
/// looks a week ahead, so these are for the events after that.
@visibleForTesting
List<HostAttentionItem> hostTodayWaitingItems(
  List<HostRequest> rows,
  List<HostAttentionItem> listed,
) {
  final covered = <HostTodayRequestFocus>{
    for (final item in listed)
      if (hostTodayRequestKindOf(item.kind) case final kind?)
        if (item.eventId ?? item.destination.eventId case final eventId?)
          HostTodayRequestFocus(eventId: eventId, kind: kind),
  };
  final waiting = <HostTodayRequestFocus, List<HostRequest>>{};
  for (final row in rows) {
    final focus = HostTodayRequestFocus(eventId: row.eventId, kind: row.kind);
    if (!covered.contains(focus)) (waiting[focus] ??= []).add(row);
  }
  return List<HostAttentionItem>.unmodifiable([
    for (final MapEntry(key: focus, value: people) in waiting.entries)
      HostAttentionItem.onPhone(
        switch (focus.kind) {
          HostRequestKind.request => HostAttentionKind.eventJoinRequestReview,
          HostRequestKind.waitlist => HostAttentionKind.eventWaitlistReview,
        },
        sourceId: focus.eventId,
        eventId: focus.eventId,
        dueAt: people.first.eventStart,
        context: HostAttentionContext(
          eventName: people.first.eventName,
          count: people.length,
        ),
      ),
  ]);
}

/// The thirty-day report as stats, or null while it is first read. A failed
/// read gives no stats rather than an error, since the rest of Today stands.
List<HostTodayStat>? _stats(Ref ref, HostTodayRequest request) {
  final session = catchAsyncStateFromAsyncValue(
    ref.watch(authenticatedSessionProvider),
  ).value;
  if (session == null) return null;
  final timezone =
      catchAsyncStateFromAsyncValue(
        ref.watch(hostAnalyticsDeviceTimezoneProvider),
      ).value ??
      marketForCityName(request.cityName).timeZone;
  final report = catchAsyncStateFromAsyncValue(
    ref.watch(
      hostAnalyticsProvider(
        HostAnalyticsRead(
          session,
          HostAnalyticsQuery(
            organizerId: request.organizerId,
            granularity: HostAnalyticsGranularity.week,
            timezone: timezone,
          ),
        ),
      ),
    ),
  );
  final cards = report.value?.data.summaryCards;
  if (cards == null) {
    return report.hasError ? const <HostTodayStat>[] : null;
  }
  HostTodayStat? stat(
    String id,
    HostTodayStatKind kind, {
    String? currencyCode,
    HostAnalyticsFigure? figure,
  }) {
    final card = cards.where((card) => card.id == id).firstOrNull;
    if (card == null || card.status == HostAnalyticsMetricStatus.missing) {
      return null;
    }
    return HostTodayStat(
      kind: kind,
      value: card.value,
      previousValue: card.previousValue,
      currencyCode: currencyCode,
      figure: figure,
    );
  }

  return List<HostTodayStat>.unmodifiable([
    ?stat(HostAnalyticsMetricIds.bookings, HostTodayStatKind.bookings),
    ?stat(
      HostAnalyticsMetricIds.revenue,
      HostTodayStatKind.ticketSales,
      currencyCode: currencyCodeForCityName(request.cityName),
    ),
    ?stat(
      HostAnalyticsMetricIds.cameBackRate,
      HostTodayStatKind.cameBack,
      figure: HostAnalyticsFigure.percent,
    ),
    ?stat(HostAnalyticsMetricIds.followers, HostTodayStatKind.followers),
  ]);
}

/// Device-local attendance writes as attention items: a write that needs a
/// look is due now, any other is due once its review time passes.
Iterable<HostAttentionItem> _attendanceItems(
  HostAttendanceOutboxSummary outbox, {
  required List<Event> activeEvents,
  required String accountId,
  required DateTime now,
}) sync* {
  final eventsById = <String, Event>{
    for (final event in activeEvents) event.id: event,
  };
  for (final entry in outbox.entries) {
    final needsReview = entry.status == HostAttendanceOutboxStatus.needsReview;
    final reviewAt = entry.createdAt.add(HostAttendanceOutbox.reviewAfter);
    yield HostAttentionItem.onPhone(
      HostAttentionKind.attendanceSync,
      sourceId: entry.clientOperationId,
      sourceRevision: [
        entry.expectedRevision,
        entry.desiredCheckedIn,
        entry.status.name,
        entry.lastErrorCode ?? '',
      ].join(':'),
      eventId: entry.eventId,
      urgency: needsReview
          ? HostAttentionUrgency.immediate
          : HostAttentionUrgency.upcoming,
      context: HostAttentionContext(
        eventName: eventsById[entry.eventId]?.title,
        count: 1,
        errorCode: entry.lastErrorCode,
      ),
      assignedHostUid: accountId,
      openedAt: entry.createdAt,
      dueAt: needsReview ? now : reviewAt,
    );
  }
}
