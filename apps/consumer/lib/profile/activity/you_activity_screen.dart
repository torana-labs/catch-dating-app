import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_body.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_insights/data/user_analytics_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Your activity, pushed from the You tab: the guest's nights out, profile
/// views and chats over a range, read from getUserAnalytics.
class YouActivityScreen extends ConsumerStatefulWidget {
  const YouActivityScreen({super.key});

  @override
  ConsumerState<YouActivityScreen> createState() => _YouActivityScreenState();
}

class _YouActivityScreenState extends ConsumerState<YouActivityScreen> {
  var _range = YouActivityRange.month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = youActivityQuery(_range);
    final report = catchAsyncStateFromAsyncValue(
      ref.watch(userAnalyticsProvider(query)),
    );
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    // Only an empty range needs to know about the nights before it.
    final attended =
        uid == null ||
            !report.hasData ||
            report.value?.connectionSummary.eventsAttended != 0
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchAttendedEventCardsProvider(uid)),
          );
    final state = youActivityStateOf(
      range: _range,
      report: report.hasData && !(attended?.isLoading ?? false)
          ? report.value
          : null,
      error: report.hasError ? report.error : null,
      // Unread, the page speaks for the range alone, which is still true.
      attendedBefore: attended?.value?.isNotEmpty ?? true,
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('you-activity-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.youActivityTitle,
          back: CatchTopBarBack(label: l10n.youBack),
        ),
        body: YouActivityBody(
          state: state,
          onRange: (range) => setState(() => _range = range),
          onRetry: () => ref.invalidate(userAnalyticsProvider(query)),
          onSeeEvents: () => context.goNamed(Routes.exploreScreen.name),
        ),
      ),
    );
  }
}

/// The getUserAnalytics query for [range], split into its own periods.
UserAnalyticsQuery youActivityQuery(YouActivityRange range) =>
    UserAnalyticsQuery(
      rangePreset: switch (range) {
        YouActivityRange.week => UserAnalyticsRangePreset.sevenDays,
        YouActivityRange.month => UserAnalyticsRangePreset.thirtyDays,
        YouActivityRange.quarter => UserAnalyticsRangePreset.ninetyDays,
      },
      granularity: switch (range.period) {
        YouActivityPeriod.day => UserAnalyticsGranularity.day,
        YouActivityPeriod.week => UserAnalyticsGranularity.week,
        YouActivityPeriod.month => UserAnalyticsGranularity.month,
      },
    );

/// Your activity for [range] from its report. A range without a night out is
/// empty: views and chats follow events, so there is nothing to show yet.
/// Only the guest's own numbers and the tips that do not turn on interest
/// from other people are read.
YouActivityState youActivityStateOf({
  required YouActivityRange range,
  UserAnalyticsReport? report,
  Object? error,
  bool attendedBefore = false,
}) {
  if (error != null) {
    return YouActivityState(
      status: YouActivityStatus.error,
      range: range,
      error: error,
    );
  }
  if (report == null) {
    return YouActivityState(status: YouActivityStatus.loading, range: range);
  }
  final events = report.connectionSummary.eventsAttended;
  final viewsStatus = report.summaryCards
      .where((card) => card.id == 'profileViews')
      .firstOrNull
      ?.status;
  final tips = [...report.coachingTipRefs]
    ..sort((a, b) => a.priority.compareTo(b.priority));
  return YouActivityState(
    status: events == 0 ? YouActivityStatus.empty : YouActivityStatus.content,
    range: range,
    attendedBefore: attendedBefore || events > 0,
    eventsAttended: events,
    chatsStarted: report.connectionSummary.chatsStarted,
    profileViews: report.profileSummary.profileViews,
    uniqueViewers: report.profileSummary.uniqueViewers,
    viewsComing: viewsStatus != UserAnalyticsMetricStatus.ready,
    eventsByPeriod: [
      for (final point in report.trend)
        (point.periodStart, (point.metrics['eventsAttended'] ?? 0).toInt()),
    ],
    tip: [
      for (final tip in tips)
        switch (tip.copyKey) {
          'showUpToEvents' => YouActivityTip.firstEvent,
          'keepShowingUp' => YouActivityTip.keepShowingUp,
          'profileAnalyticsGrowing' => YouActivityTip.viewsStarting,
          _ => null,
        },
    ].nonNulls.firstOrNull,
  );
}
