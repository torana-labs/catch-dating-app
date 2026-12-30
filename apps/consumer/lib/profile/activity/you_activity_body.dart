import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Your activity's content: the range chips, then the guest's events, profile
/// views and chats as grey tiles, events by period, and one tip.
class YouActivityBody extends StatelessWidget {
  const YouActivityBody({
    super.key,
    required this.state,
    required this.onRange,
    required this.onRetry,
    required this.onSeeEvents,
  });

  final YouActivityState state;
  final ValueChanged<YouActivityRange> onRange;
  final VoidCallback onRetry;
  final VoidCallback onSeeEvents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ranges = CatchStack(
      key: const ValueKey<String>('you-activity-ranges'),
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g6,
      wrap: true,
      children: [
        for (final range in YouActivityRange.values)
          CatchChip.choice(
            key: ValueKey<String>('you-activity-range-${range.name}'),
            label: switch (range) {
              YouActivityRange.week => l10n.youActivityRange7,
              YouActivityRange.month => l10n.youActivityRange30,
              YouActivityRange.quarter => l10n.youActivityRange90,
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
    final format = switch (state.range.period) {
      YouActivityPeriod.day => DateFormat('EEE'),
      YouActivityPeriod.month => DateFormat('MMM'),
      YouActivityPeriod.week => DateFormat('d MMM'),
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
      YouActivityTip.viewsStarting => (
        l10n.youActivityTipStartingTitle,
        l10n.youActivityTipStartingBody,
      ),
      null => null,
    };
    // Before the first event no range has anything in it.
    final showRanges =
        state.status != YouActivityStatus.empty || state.attendedBefore;
    return CatchPageBody.screen(
      lane: showRanges ? CatchPageBodySize.reading : CatchPageBodySize.full,
      body: switch (state.status) {
        YouActivityStatus.loading || YouActivityStatus.content => null,
        YouActivityStatus.error => CatchLocalizedErrorState(
          state.error!,
          title: l10n.loadFailedYourActivity,
          context: AppErrorContext.profile,
          onRetry: onRetry,
        ),
        YouActivityStatus.empty when !state.attendedBefore =>
          CatchEmptyState.because(
            CatchEmptyReason.firstUse(
              title: l10n.emptyYourActivityTitle,
              message: l10n.youActivityEmptyMessage,
              action: CatchEmptyAction(
                key: const ValueKey<String>('you-activity-see-events'),
                label: l10n.emptyYourPlansBookedAction,
                onPressed: onSeeEvents,
              ),
            ),
            key: const ValueKey<String>('you-activity-empty'),
            icon: CatchIcons.insights,
          ),
        // Nothing wider to offer once the longest range is picked.
        YouActivityStatus.empty when state.range == YouActivityRange.quarter =>
          CatchEmptyState.because(
            CatchEmptyReason.fillsItself(
              title: l10n.emptyYourActivityRangeWithNoneTitle,
            ),
            key: const ValueKey<String>('you-activity-range-empty'),
            icon: CatchIcons.search,
          ),
        YouActivityStatus.empty => CatchEmptyState.because(
          CatchEmptyReason.noMatch(
            title: l10n.emptyYourActivityRangeWithNoneTitle,
            clear: CatchEmptyAction(
              key: const ValueKey<String>('you-activity-widest-range'),
              label: l10n.youActivityRange90,
              onPressed: () => onRange(YouActivityRange.quarter),
            ),
          ),
          key: const ValueKey<String>('you-activity-range-empty'),
          icon: CatchIcons.search,
        ),
      },
      children: [
        if (showRanges) ranges,
        ...switch (state.status) {
          YouActivityStatus.loading => [CatchSkeleton.content(child: stats)],
          YouActivityStatus.error || YouActivityStatus.empty => const [],
          YouActivityStatus.content => [
            stats,
            CatchSection(
              key: const ValueKey<String>('you-activity-chart'),
              title: switch (state.range.period) {
                YouActivityPeriod.day => l10n.youActivityByDay,
                YouActivityPeriod.month => l10n.youActivityByMonth,
                YouActivityPeriod.week => l10n.youActivityByWeek,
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
