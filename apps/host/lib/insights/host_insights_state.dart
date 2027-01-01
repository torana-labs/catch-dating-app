import 'package:catch_insights/parts/host_analytics_bar_indicator.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// The periods Insights offers.
enum HostInsightsRange { sevenDays, thirtyDays, ninetyDays }

/// Where Insights is: reading the report, showing it, or unable to read it.
enum HostInsightsStatus { loading, content, error }

/// The figures at the top of Insights.
enum HostInsightsStatKind { bookings, ticketSales, cameBack, followers }

@immutable
class HostInsightsStat {
  const HostInsightsStat({
    required this.kind,
    required this.value,
    this.previousValue,
    this.currencyCode,
    this.figure,
  });

  final HostInsightsStatKind kind;
  final num value;

  /// The same figure for the period before, for the change note.
  final num? previousValue;

  /// Set for money in minor units.
  final String? currencyCode;

  /// How the value is written; null is a count, or money with a currency.
  final HostAnalyticsFigure? figure;
}

/// The numbers that cover all time, whatever the period. A figure not read
/// yet is null and shows as a dash.
@immutable
class HostInsightsAllTime {
  const HostInsightsAllTime({
    required this.followers,
    this.rating,
    this.reviewCount = 0,
    this.toAnswer,
    this.eventsHosted,
    this.showsCameBack = false,
    this.cameBack,
  });

  final int followers;

  /// The average of [reviewCount] reviews from people who came; null before
  /// the first.
  final double? rating;
  final int reviewCount;

  /// Reviews without a reply, among the newest ones read.
  final int? toAnswer;
  final int? eventsHosted;

  /// This person may see the guests, so the row that opens them shows.
  final bool showsCameBack;

  /// Guests who came to more than one event.
  final int? cameBack;
}

/// Everything the Insights body shows for one period, as plain values.
@immutable
class HostInsightsState {
  const HostInsightsState({
    required this.status,
    required this.range,
    this.stats = const <HostInsightsStat>[],
    this.bars = const <HostAnalyticsBar>[],
    this.sources = const <HostAnalyticsSourceShare>[],
    this.visits = 0,
    this.linkClicks = 0,
    this.searchAppearances = 0,
    this.nights = const <HostAnalyticsNight>[],
    this.refreshFailedMinutes,
    this.error,
    this.stackTrace,
  });

  const HostInsightsState.loading(this.range)
    : status = HostInsightsStatus.loading,
      stats = const <HostInsightsStat>[],
      bars = const <HostAnalyticsBar>[],
      sources = const <HostAnalyticsSourceShare>[],
      visits = 0,
      linkClicks = 0,
      searchAppearances = 0,
      nights = const <HostAnalyticsNight>[],
      refreshFailedMinutes = null,
      error = null,
      stackTrace = null;

  /// A report of the usual length, whose shape the page loads in.
  static final sample = HostInsightsState(
    status: HostInsightsStatus.loading,
    range: HostInsightsRange.thirtyDays,
    stats: const [
      HostInsightsStat(
        kind: HostInsightsStatKind.bookings,
        value: 100,
        previousValue: 90,
      ),
      HostInsightsStat(
        kind: HostInsightsStatKind.followers,
        value: 100,
        previousValue: 90,
      ),
    ],
    bars: [
      for (var week = 0; week < 5; week += 1)
        HostAnalyticsBar(
          periodStart: DateTime(2026, 1, 1 + week * 7),
          value: 1,
        ),
    ],
    visits: 100,
    linkClicks: 100,
    nights: [
      for (var night = 0; night < 3; night += 1)
        HostAnalyticsNight(
          eventId: 'sample-$night',
          title: CatchSkeleton.sampleRecordTitle,
          startTime: DateTime(2026, 1, 1 + night),
          booked: 10,
          capacity: 10,
        ),
    ],
  );

  final HostInsightsStatus status;
  final HostInsightsRange range;
  final List<HostInsightsStat> stats;

  /// Bookings per day over seven days, per week otherwise, oldest first.
  final List<HostAnalyticsBar> bars;

  /// Link clicks on the organizer's page by where the visitor came from.
  final List<HostAnalyticsSourceShare> sources;

  /// Visits to the organizer's page in the period.
  final int visits;

  /// Clicks on the page's links in the period.
  final int linkClicks;

  /// Times a search on the website showed the organizer in the period.
  final int searchAppearances;

  /// The period's events, fullest first.
  final List<HostAnalyticsNight> nights;

  /// Set when a refresh of the report on screen failed or timed out: the
  /// kept report's age in minutes, for "Couldn't refresh. Updated 4 min ago".
  final int? refreshFailedMinutes;
  final Object? error;
  final StackTrace? stackTrace;

  /// Bars are one per day on the seven-day view.
  bool get daily => range == HostInsightsRange.sevenDays;

  bool get hasBookings => bars.any((bar) => bar.value > 0);

  bool get hasSources => sources.any((share) => share.count > 0);

  bool get hasVisits => visits > 0 || linkClicks > 0;

  bool get hasSearches => searchAppearances > 0;
}
