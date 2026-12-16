import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_dating_app/contexts/insights/data/user_analytics_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Your activity's content: the range chips, then the guest's events, profile
/// views and chats as grey tiles, events by period, and one tip.
class YouActivityBody extends StatelessWidget {
  const YouActivityBody({
    super.key,
    required this.state,
    required this.onRange,
    required this.onRetry,
  });

  final YouActivityState state;
  final ValueChanged<UserAnalyticsRangePreset> onRange;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ranges = CatchStack(
      key: const ValueKey<String>('you-activity-ranges'),
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g6,
      wrap: true,
      children: [
        for (final range in youActivityRanges)
          CatchChip.choice(
            key: ValueKey<String>('you-activity-range-${range.wireValue}'),
            label: switch (range) {
              UserAnalyticsRangePreset.sevenDays => l10n.youActivityRange7,
              UserAnalyticsRangePreset.ninetyDays => l10n.youActivityRange90,
              _ => l10n.youActivityRange30,
            },
            selected: state.range == range,
            mode: CatchChipMode.single,
            size: CatchChipSize.sm,
            onPressed: () => onRange(range),
          ),
      ],
    );
    final stats = CatchStack(
      key: const ValueKey<String>('you-activity-stats'),
      direction: CatchStackDirection.row,
      equal: true,
      children: [
        CatchMetricTile.stat(
          label: l10n.youActivityEvents,
          value: '${state.eventsAttended}',
        ),
        CatchMetricTile.stat(
          label: l10n.youActivityViews,
          value: '${state.profileViews}',
          note: state.viewsComing
              ? l10n.youActivityViewsComing
              : state.uniqueViewers > 0
              ? l10n.youActivityViewsFrom(count: state.uniqueViewers)
              : null,
        ),
        CatchMetricTile.stat(
          label: l10n.youActivityChats,
          value: '${state.chatsStarted}',
        ),
      ],
    );
    final format = switch (state.granularity) {
      UserAnalyticsGranularity.day => DateFormat('EEE'),
      UserAnalyticsGranularity.month => DateFormat('MMM'),
      UserAnalyticsGranularity.week => DateFormat('d MMM'),
    };
    final tip = switch (state.tip) {
      'showUpToEvents' => (
        l10n.youActivityTipFirstTitle,
        l10n.youActivityTipFirstBody,
      ),
      'keepShowingUp' => (
        l10n.youActivityTipKeepTitle,
        l10n.youActivityTipKeepBody,
      ),
      'profileAnalyticsGrowing' => (
        l10n.youActivityTipStartingTitle,
        l10n.youActivityTipStartingBody,
      ),
      _ => null,
    };
    return CatchPageBody.screen(
      lane: CatchPageBodySize.reading,
      variant: CatchPageBodyVariant.fixed,
      children: [
        ranges,
        ...switch (state.status) {
          YouActivityStatus.loading => [CatchSkeleton.content(child: stats)],
          YouActivityStatus.error => [
            CatchLocalizedErrorState(
              state.error!,
              context: AppErrorContext.profile,
              onRetry: onRetry,
            ),
          ],
          YouActivityStatus.empty => [
            CatchEmptyState(
              key: const ValueKey<String>('you-activity-empty'),
              icon: CatchIcons.insightsOutlined,
              title: l10n.youActivityEmptyTitle,
              message: l10n.youActivityEmptyMessage,
            ),
          ],
          YouActivityStatus.content => [
            stats,
            CatchSection(
              key: const ValueKey<String>('you-activity-chart'),
              title: switch (state.granularity) {
                UserAnalyticsGranularity.day => l10n.youActivityByDay,
                UserAnalyticsGranularity.month => l10n.youActivityByMonth,
                UserAnalyticsGranularity.week => l10n.youActivityByWeek,
              },
              dividers: CatchSectionPlacement.none,
              children: [
                CatchBarIndicator.chart(
                  label: l10n.youActivityChartLabel,
                  bars: [
                    for (final (start, count) in state.eventsByPeriod)
                      CatchBarIndicatorBar(
                        label: format.format(start),
                        value: count,
                      ),
                  ],
                ),
              ],
            ),
            if (tip case (final title, final body))
              CatchSurface(
                key: const ValueKey<String>('you-activity-tip'),
                padding: CatchSurfacePadding.md,
                child: CatchStack(
                  gap: CatchStackGap.g4,
                  children: [
                    CatchText(title, variant: CatchTextVariant.titleRow),
                    CatchText(
                      body,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ],
                ),
              ),
          ],
        },
      ],
    );
  }
}
