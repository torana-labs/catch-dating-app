import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_host_app/insights/widgets/host_insights_all_time_section.dart';
import 'package:catch_host_app/insights/widgets/host_insights_bookings_section.dart';
import 'package:catch_host_app/insights/widgets/host_insights_nights_section.dart';
import 'package:catch_host_app/insights/widgets/host_insights_sources_section.dart';
import 'package:catch_host_app/insights/widgets/host_insights_stats_section.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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

  /// Reads the report again after that failed; one read before stays on screen
  /// meanwhile.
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
    final refreshFailedMinutes = state.refreshFailedMinutes;
    final refreshFailed = refreshFailedMinutes == null
        ? null
        : CatchNotice.inline(
            key: const ValueKey<String>('host-insights-refresh-failed'),
            body: l10n.hostInsightsRefreshFailed(
              minutes: refreshFailedMinutes,
              // Past two hours the minutes no longer matter.
              length: CatchCopyScope.of(context).duration(
                refreshFailedMinutes > 2 * Duration.minutesPerHour
                    ? refreshFailedMinutes -
                          refreshFailedMinutes % Duration.minutesPerHour
                    : refreshFailedMinutes,
              ),
            ),
            tone: CatchNoticeTone.neutral,
            actions: [
              if (onRetryRefresh != null)
                CatchNoticeAction.reload(
                  label: l10n.sharedActionTryAgain,
                  onPressed: onRetryRefresh,
                ),
            ],
          );
    return CatchDataBody<HostInsightsState>(
      data: switch (state.status) {
        HostInsightsStatus.loading => const CatchData.loading(),
        HostInsightsStatus.error => catchDataFailed(
          context,
          state.error!,
          failed: l10n.hostOrganizerTabNumbersFailedTitle,
          errorContext: AppErrorContext.organizer,
          onRetry: onRetryRefresh,
        ),
        HostInsightsStatus.content => CatchData.ready(state),
      },
      sample: HostInsightsState.sample,
      header: period,
      sectionsBuilder: (state) => [
        ?refreshFailed,
        if (state.stats.isNotEmpty)
          HostInsightsStatsSection(stats: state.stats),
        HostInsightsBookingsSection(state: state),
      ],
      asideBuilder: (state) => [
        HostInsightsSourcesSection(state: state),
        HostInsightsNightsSection(
          showMonths: state.range == HostInsightsRange.ninetyDays,
          nights: state.nights,
          onOpenNight: onOpenNight,
        ),
        if (allTime case final all?)
          HostInsightsAllTimeSection(
            all: all,
            onOpenReviews: onOpenReviews,
            onOpenCameBack: onOpenCameBack,
          ),
      ],
    );
  }
}
