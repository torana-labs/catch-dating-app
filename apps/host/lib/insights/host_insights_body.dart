import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_bar_indicator.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Insights in board order: the period, the stats, bookings over time,
/// where visitors came from, the fullest nights and the all-time numbers in
/// one column; on expanded windows a feed with the stats and bookings on the
/// left and the rest on the right.
class HostInsightsBody extends StatelessWidget {
  const HostInsightsBody({
    super.key,
    required this.state,
    required this.onRangeChanged,
    required this.onOpenNight,
    this.onRetryRefresh,
    this.allTime,
    this.onOpenReviews,
    this.onOpenCameBack,
  });

  final HostInsightsState state;
  final ValueChanged<HostInsightsRange> onRangeChanged;
  final ValueChanged<HostAnalyticsNight> onOpenNight;

  /// Refreshes the report again after a refresh failed; the kept report
  /// stays on screen meanwhile.
  final VoidCallback? onRetryRefresh;

  /// The numbers that cover all time; null until they can be read.
  final HostInsightsAllTime? allTime;

  /// Opens every review, the ones to answer first.
  final VoidCallback? onOpenReviews;

  /// Opens People on the guests who came back.
  final VoidCallback? onOpenCameBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final period = CatchPageTabBar<HostInsightsRange>.segmented(
      key: const ValueKey<String>('host-insights-period'),
      selected: state.range,
      label: l10n.hostInsightsPeriodLabel,
      onChanged: onRangeChanged,
      options: [
        for (final range in HostInsightsRange.values)
          CatchOption(
            value: range,
            label: switch (range) {
              HostInsightsRange.sevenDays => l10n.hostInsightsPeriodSevenDays,
              HostInsightsRange.thirtyDays => l10n.hostInsightsPeriodThirtyDays,
              HostInsightsRange.ninetyDays => l10n.hostInsightsPeriodNinetyDays,
            },
          ),
      ],
    );
    if (state.status == HostInsightsStatus.loading) {
      return CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [period, const _HostInsightsLoading()],
        ),
      );
    }

    final refreshFailedMinutes = state.refreshFailedMinutes;
    final refreshFailed = refreshFailedMinutes == null
        ? null
        : CatchNotice.inline(
            key: const ValueKey<String>('host-insights-refresh-failed'),
            body: l10n.hostInsightsRefreshFailed(minutes: refreshFailedMinutes),
            tone: CatchNoticeTone.neutral,
            action: onRetryRefresh == null
                ? null
                : CatchNoticeAction(
                    label: l10n.sharedActionTryAgain,
                    onPressed: onRetryRefresh,
                  ),
          );
    final bookingsTitle = state.daily
        ? l10n.hostInsightsBookingsEachDay
        : l10n.hostInsightsBookingsEachWeek;
    final stats = state.stats.isEmpty
        ? null
        : _HostInsightsStatRow(stats: state.stats);
    final bookings = CatchSection(
      title: bookingsTitle,
      whenEmpty: CatchEmptyReason.fillsItself(
        title: l10n.emptyInsightsBookingsTitle,
      ),
      children: [
        if (state.hasBookings)
          HostAnalyticsBarIndicator(
            bars: state.bars,
            label: bookingsTitle,
            daily: state.daily,
          ),
      ],
    );
    final sources = !state.hasSources && !state.hasVisits && !state.hasSearches
        ? null
        : CatchSection(
            title: l10n.hostInsightsSourcesTitle,
            children: [
              if (state.hasSources)
                HostAnalyticsSourceMeter(
                  shares: state.sources,
                  label: l10n.hostInsightsSourcesTitle,
                ),
              if (state.hasVisits)
                CatchIndexRow(
                  key: const ValueKey<String>('host-insights-visits'),
                  title: l10n.hostInsightsVisits(count: state.visits),
                  subtitle: l10n.hostInsightsLinkClicks(
                    count: state.linkClicks,
                  ),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              if (state.hasSearches)
                CatchIndexRow(
                  key: const ValueKey<String>('host-insights-searches'),
                  title: l10n.hostInsightsSearches(
                    count: state.searchAppearances,
                  ),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          );
    // Left out with no nights: the bookings above already say so.
    final nights = switch (CatchFilled.of(state.nights)) {
      null => null,
      final nights => CatchSection(
        title: l10n.hostInsightsFullestNightsTitle,
        children: [
          for (final night in nights)
            HostAnalyticsNightRow(
              key: ValueKey<String>('host-insights-night-${night.eventId}'),
              night: night,
              onTap: () => onOpenNight(night),
            ),
        ],
      ),
    };

    final locale = Localizations.localeOf(context).toLanguageTag();
    String allTimeCount(int? value) =>
        value == null ? '–' : NumberFormat.decimalPattern(locale).format(value);
    // The numbers the period does not change.
    final all = switch (allTime) {
      final all? => CatchSection(
        title: l10n.hostsHostAnalyticsLabelAllTime,
        children: [
          CatchIndexRow(
            key: const ValueKey<String>('host-insights-rating'),
            title: l10n.hostInsightsRating,
            subtitle: (all.toAnswer ?? 0) == 0
                ? l10n.hostInsightsRatingReviews(count: all.reviewCount)
                : l10n.hostInsightsRatingToAnswer(
                    reviews: l10n.hostInsightsRatingReviews(
                      count: all.reviewCount,
                    ),
                    count: all.toAnswer ?? 0,
                  ),
            end: switch (all.rating) {
              final rating? => CatchRowEnd.value(
                NumberFormat('0.0', locale).format(rating),
              ),
              null => const CatchRowEnd.opens(),
            },
            onTap: onOpenReviews,
          ),
          CatchIndexRow(
            title: l10n.hostOrganizerStatFollowers,
            end: CatchRowEnd.value(allTimeCount(all.followers)),
            onTap: null,
          ),
          CatchIndexRow(
            title: l10n.hostsHostOrganizerLabelEventsHosted,
            end: CatchRowEnd.value(allTimeCount(all.eventsHosted)),
            onTap: null,
          ),
          if (all.showsCameBack)
            CatchIndexRow(
              key: const ValueKey<String>('host-insights-came-back'),
              title: l10n.hostInsightsCameBackAllTime,
              subtitle: l10n.hostInsightsCameBackAllTimeNote,
              end: CatchRowEnd.value(allTimeCount(all.cameBack)),
              onTap: onOpenCameBack,
            ),
        ],
      ),
      null => null,
    };

    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            CatchStack(
              gap: CatchStackGap.g28,
              children: [period, ?refreshFailed, ?stats, bookings],
            ),
            CatchStack(
              gap: CatchStackGap.g28,
              children: [?sources, ?nights, ?all],
            ),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          period,
          ?refreshFailed,
          ?stats,
          bookings,
          ?sources,
          ?nights,
          ?all,
        ],
      ),
    );
  }
}

/// The stats two to a row, in equal widths; four stats make two rows.
class _HostInsightsStatRow extends StatelessWidget {
  const _HostInsightsStatRow({required this.stats});

  const _HostInsightsStatRow.placeholder()
    : stats = const [
        HostInsightsStat(kind: HostInsightsStatKind.bookings, value: 0),
        HostInsightsStat(kind: HostInsightsStatKind.ticketSales, value: 0),
      ];

  final List<HostInsightsStat> stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget tile(HostInsightsStat stat) => HostAnalyticsMetricTile(
      label: switch (stat.kind) {
        HostInsightsStatKind.bookings => l10n.hostTodayStatBookings,
        HostInsightsStatKind.ticketSales => l10n.hostTodayStatTicketSales,
        HostInsightsStatKind.cameBack => l10n.hostInsightsCameBack,
        HostInsightsStatKind.followers => l10n.hostOrganizerStatFollowers,
      },
      value: stat.value,
      previousValue: stat.previousValue,
      currencyCode: stat.currencyCode,
      figure: stat.figure,
    );
    return CatchStack(
      children: [
        for (var start = 0; start < stats.length; start += 2)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final stat in stats.skip(start).take(2)) tile(stat),
            ],
          ),
      ],
    );
  }
}

/// The loading shape under the period: the stats, then the chart and
/// night rows, drawn from the real components.
class _HostInsightsLoading extends StatelessWidget {
  const _HostInsightsLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.hostInsightsFullestNightsTitle,
      subtitle: l10n.hostInsightsCameBackAllTimeNote,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          const _HostInsightsStatRow.placeholder(),
          CatchSection(
            title: l10n.hostInsightsBookingsEachWeek,
            children: [row],
          ),
          CatchSection(
            title: l10n.hostInsightsFullestNightsTitle,
            children: [row, row],
          ),
        ],
      ),
    );
  }
}
