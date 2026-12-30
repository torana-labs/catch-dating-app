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
import 'package:catch_organizers/domain/agent_approval.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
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
/// the host's agents ask for ([hostTodayWithAgentApprovals]) and the refunds
/// its owner makes by hand ([hostTodayWithRefunds]). Nothing here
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
  final report = _report(ref, request);
  final cards = report?.value?.data.summaryCards;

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
    lastThirtyDays: cards == null
        ? const <HostTodayStat>[]
        : _stats(cards, request),
    statsPending: cards == null && !(report?.hasError ?? false),
    statsFailed: cards == null && (report?.hasError ?? false),
  );
}

/// Adds what the host's own agents ask them to approve to Needs you; null
/// [approvals] is a host with no session yet.
///
/// The screen watches that read, never this file's provider: it refetches on
/// every return, and a provider that rebuilds on its answer returns to it at
/// once, which would ask the server again without end.
HostTodayState hostTodayWithAgentApprovals(
  HostTodayState state,
  CatchAsyncState<List<AgentApproval>>? approvals,
) {
  if (approvals == null) return state;
  final asked = approvals.value ?? const <AgentApproval>[];
  return state.withNeedsYou(
    state.needsYou.withAgentApprovals(
      asked.isEmpty
          ? null
          : HostTodayAgentApprovals(
              headline: asked.first.headline,
              count: asked.length,
            ),
      // A failed read is left to the push and Connected agents: it is a
      // function call, so offline at the door it would always fail, while
      // Today's listeners still answer.
      checking: approvals.value == null && !approvals.hasError,
    ),
  );
}

/// Adds the refunds the organizer's owner still makes by hand to Needs you;
/// null [refunds] is a host, who can't make them. Oldest due comes first in
/// the list, so it says how long a guest has waited.
///
/// Like the approvals, it is a function call: a failed read stays quiet here
/// and Sales says so.
HostTodayState hostTodayWithRefunds(
  HostTodayState state,
  CatchAsyncState<List<OrganizerRefund>>? refunds,
) {
  if (refunds == null) return state;
  final owed = refunds.value ?? const <OrganizerRefund>[];
  final amounts = <String, int>{};
  for (final refund in owed) {
    amounts.update(
      refund.currency,
      (total) => total + refund.amountMinor,
      ifAbsent: () => refund.amountMinor,
    );
  }
  return state.withNeedsYou(
    state.needsYou.withRefunds(
      owed.isEmpty
          ? null
          : HostTodayRefunds(
              count: owed.length,
              amounts: amounts,
              dueSince: owed.first.dueSince,
            ),
      checking: refunds.value == null && !refunds.hasError,
    ),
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
  /// an error, the outbox read and the thirty-day report. A healthy listener
  /// is left alone.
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
    final report = _reportRead(
      request,
      session: _ref.read(authenticatedSessionProvider),
      timezone: _ref.read(hostAnalyticsDeviceTimezoneProvider),
    );
    if (report != null && _ref.read(hostAnalyticsProvider(report)).hasError) {
      _ref.invalidate(hostAnalyticsProvider(report));
    }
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
  // Rebuild from the original sources, never from an already merged list.
  final items = <HostAttentionItem>[
    ...?projection?.items,
    if (outbox.value case final summary?)
      ..._attendanceItems(
        summary,
        activeEvents: active,
        accountId: request.accountId,
        now: request.now,
      ),
  ]..sort(compareHostAttentionItems);
  final requests = catchAsyncStateFromAsyncValue(
    ref.watch(hostOrganizerRequestsProvider(request.organizerId)),
  );
  final waiting = requests.value;
  final doors = featured?.startTime;
  return HostTodayNeedsYou(
    items: List<HostAttentionItem>.unmodifiable(items),
    requests: waiting?.rows ?? const <HostRequest>[],
    requestGroups: waiting == null
        ? const <HostTodayRequestGroup>[]
        : hostTodayRequestGroups(waiting.rows, items),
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

/// The waiting people no join request or waitlist attention item covers,
/// one group per event and kind, in [rows] order (soonest event first, then
/// the oldest ask).
@visibleForTesting
List<HostTodayRequestGroup> hostTodayRequestGroups(
  List<HostRequest> rows,
  List<HostAttentionItem> items,
) {
  final covered = <HostTodayRequestFocus>{
    for (final item in items)
      if (hostTodayRequestKindOf(item.kind) case final kind?)
        if (item.eventId ?? item.destination.eventId case final eventId?)
          HostTodayRequestFocus(eventId: eventId, kind: kind),
  };
  final groups = <HostTodayRequestFocus, HostTodayRequestGroup>{};
  for (final row in rows) {
    final focus = HostTodayRequestFocus(eventId: row.eventId, kind: row.kind);
    if (covered.contains(focus)) continue;
    final group = groups[focus];
    groups[focus] = HostTodayRequestGroup(
      focus: focus,
      eventName: row.eventName,
      eventStart: row.eventStart,
      count: (group?.count ?? 0) + 1,
    );
  }
  return List<HostTodayRequestGroup>.unmodifiable(groups.values);
}

/// Which thirty-day report Today asks for; null until the session is known.
HostAnalyticsRead? _reportRead(
  HostTodayRequest request, {
  required AsyncValue<AuthenticatedSession?> session,
  required AsyncValue<String?> timezone,
}) => switch (catchAsyncStateFromAsyncValue(session).value) {
  null => null,
  final session => HostAnalyticsRead(
    session,
    HostAnalyticsQuery(
      organizerId: request.organizerId,
      granularity: HostAnalyticsGranularity.week,
      timezone:
          catchAsyncStateFromAsyncValue(timezone).value ??
          marketForCityName(request.cityName).timeZone,
    ),
  ),
};

/// The thirty-day report. It fails on its own: the rest of Today stands.
CatchAsyncState<CachedRead<HostAnalyticsReport>>? _report(
  Ref ref,
  HostTodayRequest request,
) {
  final read = _reportRead(
    request,
    session: ref.watch(authenticatedSessionProvider),
    timezone: ref.watch(hostAnalyticsDeviceTimezoneProvider),
  );
  return read == null
      ? null
      : catchAsyncStateFromAsyncValue(ref.watch(hostAnalyticsProvider(read)));
}

/// The report's cards as Today's stats, without the ones that have no figure.
List<HostTodayStat> _stats(
  List<HostAnalyticsMetricCard> cards,
  HostTodayRequest request,
) {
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
    yield HostAttentionItem(
      id: 'local-attendance-${entry.clientOperationId}',
      kind: HostAttentionKind.attendanceSync,
      scope: HostAttentionScope.event,
      sourceOwner: HostAttentionSourceOwner.hostAttendanceOutbox,
      sourceId: entry.clientOperationId,
      sourceRevision: [
        entry.expectedRevision,
        entry.desiredCheckedIn,
        entry.status.name,
        entry.lastErrorCode ?? '',
      ].join(':'),
      eventId: entry.eventId,
      status: HostAttentionStatus.open,
      consequence: HostAttentionConsequence.requiresReconciliation,
      blocking: false,
      urgency: needsReview
          ? HostAttentionUrgency.immediate
          : HostAttentionUrgency.upcoming,
      destination: HostAttentionDestination(
        route: HostAttentionDestinationRoute.hostEventManage,
        section: 'guests',
        eventId: entry.eventId,
      ),
      context: HostAttentionContext(
        eventName: eventsById[entry.eventId]?.title,
        count: 1,
        errorCode: entry.lastErrorCode,
      ),
      dedupeKey: 'attendanceSync:${entry.clientOperationId}',
      policyVersion: hostAttentionPolicyVersion,
      resolutionVersion: 1,
      assignedHostUid: accountId,
      openedAt: entry.createdAt,
      dueAt: needsReview ? now : reviewAt,
      // Local observations remain actionable until replayed or dismissed.
      expiresAt: null,
    );
  }
}
