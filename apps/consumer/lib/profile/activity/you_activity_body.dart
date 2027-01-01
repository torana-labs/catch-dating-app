import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Your activity's content: the range chips, then the guest's events, profile
/// views and chats as grey tiles, events by period, and one tip.
class YouActivityBody extends StatelessWidget {
  const YouActivityBody({
    super.key,
    required this.state,
    required this.onRange,
    required this.onRetry,
    required this.onFindEvents,
  });

  final YouActivityState state;
  final ValueChanged<YouActivityRange> onRange;
  final VoidCallback onRetry, onFindEvents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ranges = CatchPageTabBar<YouActivityRange>.segmented(
      key: const ValueKey<String>('you-activity-ranges'),
      options: [
        for (final range in YouActivityRange.values)
          CatchOption(
            value: range,
            label: switch (range) {
              YouActivityRange.week => l10n.youActivityRange7,
              YouActivityRange.month => l10n.youActivityRange30,
              YouActivityRange.quarter => l10n.youActivityRange90,
            },
          ),
      ],
      selected: state.range,
      onChanged: onRange,
    );
    final stats = CatchMetricSection(
      key: const ValueKey<String>('you-activity-stats'),
      children: [
        CatchMetricTile.stat(
          label: l10n.youActivityEvents,
          value: '${state.eventsAttended}',
        ),
        CatchMetricTile.stat(
          label: l10n.youActivityViews,
          // A count still being collected is not a zero.
          value: state.viewsComing ? '–' : '${state.profileViews}',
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
    final dateOf = switch (state.range.period) {
      YouActivityPeriod.day => AppTimeFormatters.shortWeekday,
      YouActivityPeriod.month => AppTimeFormatters.shortMonth,
      YouActivityPeriod.week => AppTimeFormatters.monthDay,
    };
    final tip = switch (state.tip) {
      YouActivityTip.firstEvent => (
        l10n.youActivityTipFirstTitle,
        l10n.youActivityTipFirstBody,
      ),
      YouActivityTip.keepShowingUp => (
        l10n.youActivityTipKeepTitle,
        l10n.youActivityTipKeepBody,
      ),
      null => null,
    };
    return CatchPageBody.screen(
      lane: CatchPageBodySize.reading,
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
              icon: CatchIcons.insights,
              title: l10n.youActivityEmptyTitle,
              message: l10n.youActivityEmptyMessage,
              actions: [
                CatchButton(
                  label: l10n.sharedActionFindEvents,
                  onPressed: onFindEvents,
                ),
              ],
            ),
          ],
          YouActivityStatus.content => [
            stats,
            CatchSection(
              key: const ValueKey<String>('you-activity-chart'),
              title: switch (state.range.period) {
                YouActivityPeriod.day => l10n.youActivityByDay,
                YouActivityPeriod.month => l10n.youActivityByMonth,
                YouActivityPeriod.week => l10n.youActivityByWeek,
              },
              children: [
                CatchBarIndicator.chart(
                  label: l10n.youActivityChartLabel,
                  bars: [
                    for (final (start, count) in state.eventsByPeriod)
                      CatchBarIndicatorBar(label: dateOf(start), value: count),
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
