import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_bar_indicator.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

// The sections of Insights, in the order the page lists them.

/// The stats two to a row, in equal widths; four stats make two rows.
class HostInsightsStatsSection extends StatelessWidget {
  const HostInsightsStatsSection({super.key, required this.stats});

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

/// Bookings over the period, a bar for each day or week.
class HostInsightsBookingsSection extends StatelessWidget {
  const HostInsightsBookingsSection({super.key, required this.state});

  final HostInsightsState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bookingsTitle = state.daily
        ? l10n.hostInsightsBookingsEachDay
        : l10n.hostInsightsBookingsEachWeek;
    return CatchSection(
      title: bookingsTitle,
      empty: l10n.hostInsightsBookingsEmpty,
      children: [
        if (state.hasBookings)
          HostAnalyticsBarIndicator(
            bars: state.bars,
            label: bookingsTitle,
            daily: state.daily,
          ),
      ],
    );
  }
}

/// Where the page's visitors came from; nothing before the first one.
class HostInsightsSourcesSection extends StatelessWidget {
  const HostInsightsSourcesSection({super.key, required this.state});

  final HostInsightsState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!state.hasSources && !state.hasVisits && !state.hasSearches) {
      return const SizedBox.shrink();
    }
    return CatchSection(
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
            subtitle: l10n.hostInsightsLinkClicks(count: state.linkClicks),
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
        if (state.hasSearches)
          CatchIndexRow(
            key: const ValueKey<String>('host-insights-searches'),
            title: l10n.hostInsightsSearches(count: state.searchAppearances),
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

/// The period's events, fullest first.
class HostInsightsNightsSection extends StatelessWidget {
  const HostInsightsNightsSection({
    super.key,
    required this.nights,
    required this.onOpenNight,
  });

  final List<HostAnalyticsNight> nights;
  final ValueChanged<HostAnalyticsNight> onOpenNight;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostInsightsFullestNightsTitle,
      empty: l10n.hostInsightsFullestNightsEmpty,
      children: [
        for (final night in nights)
          HostAnalyticsNightRow(
            key: ValueKey<String>('host-insights-night-${night.eventId}'),
            night: night,
            onTap: () => onOpenNight(night),
          ),
      ],
    );
  }
}

/// The numbers the period does not change.
class HostInsightsAllTimeSection extends StatelessWidget {
  const HostInsightsAllTimeSection({
    super.key,
    required this.all,
    this.onOpenReviews,
    this.onOpenCameBack,
  });

  final HostInsightsAllTime all;
  final VoidCallback? onOpenReviews;
  final VoidCallback? onOpenCameBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String allTimeCount(int? value) =>
        value == null ? '–' : NumberFormat.decimalPattern(locale).format(value);
    return CatchSection(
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
    );
  }
}
