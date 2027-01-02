import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_formats/domain/event_success_coach.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_host_app/events/host_event_manage_screen_state.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/data/host_event_coach.dart';
import 'package:catch_insights/parts/host_analytics_bar_indicator.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show DateUtils;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_insights_controller.g.dart';

/// Which organizer Insights is for, over which period.
@immutable
class HostInsightsRequest {
  const HostInsightsRequest({
    required this.organizerId,
    required this.range,
    this.cityName,
  });

  final String organizerId;
  final HostInsightsRange range;

  /// The organizer's city: the report's fallback timezone and its currency.
  final String? cityName;

  @override
  bool operator ==(Object other) =>
      other is HostInsightsRequest &&
      other.organizerId == organizerId &&
      other.range == range &&
      other.cityName == cityName;

  @override
  int get hashCode => Object.hash(organizerId, range, cityName);
}

/// The organizer's report for one period through the cached host-reports
/// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
/// per day or week, where visitors came from and the fullest nights.
@riverpod
HostInsightsState hostInsightsController(Ref ref, HostInsightsRequest request) {
  final read = _read(ref, request.cityName, _query(request));
  if (read == null) return HostInsightsState.loading(request.range);
  final value = ref.watch(hostAnalyticsProvider(read));
  final cached = catchAsyncStateFromAsyncValue(value).value;
  final report = cached?.data;
  if (cached == null || report == null) {
    return switch (value) {
      AsyncValue(:final error?, :final stackTrace) => HostInsightsState(
        status: HostInsightsStatus.error,
        range: request.range,
        error: error,
        stackTrace: stackTrace,
      ),
      _ => HostInsightsState.loading(request.range),
    };
  }
  // A refetch that failed or timed out keeps the report beside its error.
  final refreshFailed = switch (catchAsyncStateFromAsyncValue(value)) {
    CatchAsyncState(hasStaleError: true, retrying: false) => true,
    _ => false,
  };
  return hostInsightsStateFor(
    report,
    range: request.range,
    currencyCode: currencyCodeForCityName(request.cityName),
    refreshFailedMinutes: refreshFailed
        ? cached.age(ref.watch(appClockProvider).now()).inMinutes
        : null,
  );
}

/// The all-time numbers under the report; null until the organizer is read.
/// Followers and the rating come with the organizer, the hosted events are
/// counted once, and the guests who came back are read only for someone who
/// may see the guests.
@riverpod
HostInsightsAllTime? hostInsightsAllTime(Ref ref, String organizerId) {
  T? read<T>(AsyncValue<T> value) => catchAsyncStateFromAsyncValue(value).value;
  final organizer = read(ref.watch(watchOrganizerProvider(organizerId)));
  final uid = read(ref.watch(uidProvider));
  if (organizer == null || uid == null) return null;
  final seesGuests = ref
      .watch(
        organizerMemberProvider(
          OrganizerTabRequest(organizer: organizer, uid: uid),
        ),
      )
      .has(OrganizerPermission.guests);
  final rating = organizer.verifiedRating;
  return HostInsightsAllTime(
    followers: organizer.memberCount,
    rating: rating?.average,
    reviewCount: rating?.count ?? 0,
    toAnswer: read(
      ref.watch(watchReviewsForOrganizerProvider(organizerId)),
    )?.where((review) => review.ownerResponse == null).length,
    eventsHosted: read(ref.watch(hostedEventCountProvider(organizerId))),
    showsCameBack: seesGuests,
    cameBack: seesGuests
        ? read(
            ref.watch(hostCrmSummaryProvider(organizerId)),
          )?.repeatAttendeeCount
        : null,
  );
}

/// The commands Insights and the event report run on their reads.
@riverpod
HostInsightsActions hostInsightsActions(Ref ref) => HostInsightsActions(ref);

/// Starts the reports' reads again after a failure.
class HostInsightsActions {
  HostInsightsActions(this._ref);

  final Ref _ref;

  /// Starts the report read again after it failed.
  void retryInsights(HostInsightsRequest request) {
    final read = _readNow(_ref, request.cityName, _query(request));
    if (read != null) _ref.invalidate(hostAnalyticsProvider(read));
  }

  /// Starts again the reads behind the event report after the roster failed.
  void retryEventReport(HostEventReportRequest request) {
    _ref.invalidate(watchEventParticipationRosterProvider(request.event.id));
    final read = _readNow(_ref, request.cityName, request.query);
    if (read != null && _ref.read(hostAnalyticsProvider(read)).hasError) {
      _ref.invalidate(hostAnalyticsProvider(read));
    }
  }
}

/// One report as the Insights state.
@visibleForTesting
HostInsightsState hostInsightsStateFor(
  HostAnalyticsReport report, {
  required HostInsightsRange range,
  required String currencyCode,
  int? refreshFailedMinutes,
}) {
  HostInsightsStat? stat(
    String id,
    HostInsightsStatKind kind, {
    String? currencyCode,
    HostAnalyticsFigure? figure,
  }) {
    final card = report.metric(id);
    if (card == null) return null;
    return HostInsightsStat(
      kind: kind,
      value: card.value,
      previousValue: card.previousValue,
      currencyCode: currencyCode,
      figure: figure,
    );
  }

  // The report's times are instants; its days are the ones of its time zone.
  final known = isIanaTimeZone(report.timezone);
  DateTime there(DateTime instant) =>
      known ? timeZoneCalendarDateAtInstant(instant, report.timezone) : instant;
  final nights =
      [
        for (final event in report.topEvents)
          if (event.bookedCount > 0) event,
      ]..sort((a, b) {
        final fill = b.fillRate.compareTo(a.fillRate);
        return fill != 0 ? fill : b.bookedCount.compareTo(a.bookedCount);
      });
  return HostInsightsState(
    status: HostInsightsStatus.content,
    range: range,
    refreshFailedMinutes: refreshFailedMinutes,
    stats: List.unmodifiable([
      ?stat(HostAnalyticsMetricIds.bookings, HostInsightsStatKind.bookings),
      ?stat(
        HostAnalyticsMetricIds.revenue,
        HostInsightsStatKind.ticketSales,
        currencyCode: report.moneyCurrency(market: currencyCode),
      ),
      ?stat(
        HostAnalyticsMetricIds.cameBackRate,
        HostInsightsStatKind.cameBack,
        figure: HostAnalyticsFigure.percent,
      ),
      ?stat(HostAnalyticsMetricIds.followers, HostInsightsStatKind.followers),
    ]),
    bars: List.unmodifiable([
      for (final point in report.trend)
        HostAnalyticsBar(
          periodStart: there(point.periodStart),
          value: point.metrics[HostAnalyticsTrendKeys.bookings] ?? 0,
          partial: point.periodEnd.isAfter(report.generatedAt),
        ),
    ]),
    sources: List.unmodifiable([
      for (final entry in report.linkSummary.trafficSources.entries)
        HostAnalyticsSourceShare(source: entry.key.name, count: entry.value),
    ]),
    visits: report.discoverySummary.listingViews,
    linkClicks: report.discoverySummary.linkClicks,
    searchAppearances: report.discoverySummary.searchAppearances,
    nights: List.unmodifiable([
      for (final event in nights.take(3))
        HostAnalyticsNight(
          eventId: event.eventId,
          title: event.title,
          startTime: there(event.startTime),
          booked: event.bookedCount,
          capacity: event.fillRate > 0
              ? (event.bookedCount * 100 / event.fillRate).round()
              : null,
          rating: event.averageRating > 0 ? event.averageRating : null,
        ),
    ]),
  );
}

HostAnalyticsQuery _query(HostInsightsRequest request) => HostAnalyticsQuery(
  organizerId: request.organizerId,
  rangePreset: switch (request.range) {
    HostInsightsRange.sevenDays => HostAnalyticsRangePreset.sevenDays,
    HostInsightsRange.thirtyDays => HostAnalyticsRangePreset.thirtyDays,
    HostInsightsRange.ninetyDays => HostAnalyticsRangePreset.ninetyDays,
  },
  granularity: request.range == HostInsightsRange.sevenDays
      ? HostAnalyticsGranularity.day
      : HostAnalyticsGranularity.week,
);

HostAnalyticsRead? _read(Ref ref, String? cityName, HostAnalyticsQuery query) {
  final session = catchAsyncStateFromAsyncValue(
    ref.watch(authenticatedSessionProvider),
  ).value;
  if (session == null) return null;
  final timezone =
      catchAsyncStateFromAsyncValue(
        ref.watch(hostAnalyticsDeviceTimezoneProvider),
      ).value ??
      marketForCityName(cityName).timeZone;
  return HostAnalyticsRead(session, _withTimezone(query, timezone));
}

HostAnalyticsRead? _readNow(
  Ref ref,
  String? cityName,
  HostAnalyticsQuery query,
) {
  final session = ref.read(authenticatedSessionProvider).value;
  if (session == null) return null;
  final timezone =
      ref.read(hostAnalyticsDeviceTimezoneProvider).value ??
      marketForCityName(cityName).timeZone;
  return HostAnalyticsRead(session, _withTimezone(query, timezone));
}

HostAnalyticsQuery _withTimezone(HostAnalyticsQuery query, String timezone) =>
    HostAnalyticsQuery(
      organizerId: query.organizerId,
      eventId: query.eventId,
      rangePreset: query.rangePreset,
      startDate: query.startDate,
      endDate: query.endDate,
      granularity: query.granularity,
      timezone: timezone,
    );

/// Which past event the report is for, and the minute it is read.
@immutable
class HostEventReportRequest {
  HostEventReportRequest({
    required this.event,
    required DateTime now,
    this.cityName,
  }) : now = DateTime(now.year, now.month, now.day, now.hour, now.minute);

  final Event event;
  final DateTime now;
  final String? cityName;

  /// The event's report covers the ninety days before it (when bookings and
  /// payments land) to today (when reviews do), within the callable's
  /// year-long limit.
  HostAnalyticsQuery get query {
    final day = DateUtils.dateOnly(event.localStartTime);
    final start = day.subtract(const Duration(days: 90));
    final today = DateUtils.dateOnly(now);
    final latest = start.add(const Duration(days: 365));
    return HostAnalyticsQuery(
      organizerId: event.organizerId,
      eventId: event.id,
      rangePreset: HostAnalyticsRangePreset.custom,
      startDate: start,
      endDate: today.isAfter(latest)
          ? latest
          : today.isBefore(day)
          ? day
          : today,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HostEventReportRequest &&
      other.event == event &&
      other.now == now &&
      other.cityName == cityName;

  @override
  int get hashCode => Object.hash(event, now, cityName);
}

/// The report for one past event, composed from its read owners: the
/// participation roster (who booked and came), the roster view (new faces),
/// the reviews, the organizer's coming events,
/// and the event's row in the cached host report (ticket sales, payments and
/// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
/// with the event's playbook. A failed or pending report leaves those
/// figures out.
@riverpod
HostEventReportState hostEventReportController(
  Ref ref,
  HostEventReportRequest request,
) {
  final event = request.event;
  final rosterValue = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventParticipationRosterProvider(event.id)),
  );
  final roster = rosterValue.value;
  if (roster == null) {
    return switch (rosterValue) {
      CatchAsyncState(:final error?, :final stackTrace) => HostEventReportState(
        status: HostEventReportStatus.error,
        event: event,
        error: error,
        stackTrace: stackTrace,
      ),
      _ => HostEventReportState(
        status: HostEventReportStatus.loading,
        event: event,
      ),
    };
  }
  final insights = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventRosterInsightsProvider(event.id)),
  ).value;
  final guests = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  ).value;
  final reviews = catchAsyncStateFromAsyncValue(
    ref.watch(watchReviewsForEventProvider(event.id)),
  ).value;
  final coming = catchAsyncStateFromAsyncValue(
    ref.watch(
      watchActiveEventsForOrganizerProvider(
        ActiveOrganizerEventsQuery(
          organizerId: event.organizerId,
          day: request.now,
        ),
      ),
    ),
  ).value;
  final read = _read(ref, request.cityName, request.query);
  final report = read == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(hostAnalyticsProvider(read)),
        ).value?.data;
  final coach = report?.eventCoach;
  final row = report?.topEvents
      .where((row) => row.eventId == event.id)
      .firstOrNull;
  final rated = [
    for (final review in reviews ?? const <Review>[])
      if (review.rating > 0) review.rating,
  ];
  final next =
      (coming ?? const <Event>[])
          .where(
            (other) =>
                other.id != event.id &&
                !other.isCancelled &&
                other.startTime.isAfter(request.now),
          )
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  return HostEventReportState(
    status: HostEventReportStatus.content,
    event: event,
    format: catchFormatForActivity(event.activityKind),
    booked: hostManageBookedCount(event, roster),
    came: hostManageCheckedInCount(event, roster),
    newFaces: switch ((insights, guests)) {
      (final insights?, final guests?) when insights.isReadable =>
        guests
            .where(
              (guest) =>
                  guest.isCheckedIn &&
                  (insights.byAttendeeId[guest.id]?.signals.contains(
                        HostRosterInsightSignal.firstTime,
                      ) ??
                      false),
            )
            .length,
      _ => null,
    },
    // The sales are counted once a day, so on the night 0 says nothing yet.
    ticketSalesMinor:
        row?.paymentCompletedCount == 0 &&
            !event.isFree &&
            request.now.difference(event.endTime).inHours < 36
        ? null
        : row?.grossRevenueMinor,
    currencyCode: row?.currency ?? event.currency,
    payments: row?.paymentCompletedCount,
    rating: rated.isEmpty
        ? null
        : rated.fold<int>(0, (sum, rating) => sum + rating) / rated.length,
    ratingCount: reviews == null ? null : rated.length,
    stayInTouch: row == null || row.mutualMatchCount <= 0
        ? null
        : row.mutualMatchCount,
    coach: switch (coach?.scorecard) {
      final scorecard? => const EventSuccessCoach().analyze(
        playbook:
            catchAsyncStateFromAsyncValue(
              ref.watch(watchEventSuccessPlanProvider(event.id)),
            ).value?.playbook ??
            EventSuccessPlaybookLibrary.recommendedFor(
              activityType: event.activityKind,
            ),
        scorecard: scorecard,
      ),
      null => null,
    },
    coachWithheld: coach?.status == HostEventCoachStatus.withheld
        ? coach?.caption
        : null,
    reviews: reviews == null ? null : List.unmodifiable(reviews.take(2)),
    reviewCount: reviews?.length ?? 0,
    nextEvent: next.firstOrNull,
    tonight:
        DateUtils.isSameDay(
          event.localStartTime,
          event.localTime(request.now),
        ) ||
        DateUtils.isSameDay(event.localEndTime, event.localTime(request.now)),
  );
}
