import 'package:catch_dating_app/contexts/insights/data/user_analytics_repository.dart';

/// Where Your activity stands.
enum YouActivityStatus { loading, error, empty, content }

/// The ranges Your activity offers, in chip order. "This month" is left out:
/// it repeats the last 30 days and pushes the chips onto a second line.
const youActivityRanges = [
  UserAnalyticsRangePreset.sevenDays,
  UserAnalyticsRangePreset.thirtyDays,
  UserAnalyticsRangePreset.ninetyDays,
];

/// How finely each range is split into bars: days for a week, months for
/// ninety days, weeks otherwise.
UserAnalyticsGranularity youActivityGranularity(
  UserAnalyticsRangePreset range,
) => switch (range) {
  UserAnalyticsRangePreset.sevenDays => UserAnalyticsGranularity.day,
  UserAnalyticsRangePreset.ninetyDays => UserAnalyticsGranularity.month,
  _ => UserAnalyticsGranularity.week,
};

/// The coaching tips Your activity shows. The others turn on interest from
/// other people, which this screen leaves out.
const youActivityTips = {
  'showUpToEvents',
  'keepShowingUp',
  'profileAnalyticsGrowing',
};

/// What Your activity shows for one range: the guest's own events, profile
/// views and chats, events by period, and one tip. Interest from other people
/// (picks, mutual picks, follow-through) is left out on purpose.
class YouActivityState {
  const YouActivityState({
    required this.status,
    required this.range,
    this.report,
    this.error,
  });

  final YouActivityStatus status;
  final UserAnalyticsRangePreset range;
  final UserAnalyticsReport? report;
  final Object? error;

  /// The state for [range] from its report. A range without an event is
  /// empty: views and chats follow events, so there is nothing to show yet.
  factory YouActivityState.of({
    required UserAnalyticsRangePreset range,
    UserAnalyticsReport? report,
    Object? error,
  }) => YouActivityState(
    status: error != null
        ? YouActivityStatus.error
        : report == null
        ? YouActivityStatus.loading
        : report.connectionSummary.eventsAttended == 0
        ? YouActivityStatus.empty
        : YouActivityStatus.content,
    range: range,
    report: report,
    error: error,
  );

  UserAnalyticsGranularity get granularity => youActivityGranularity(range);

  int get eventsAttended => report?.connectionSummary.eventsAttended ?? 0;
  int get chatsStarted => report?.connectionSummary.chatsStarted ?? 0;
  int get profileViews => report?.profileSummary.profileViews ?? 0;
  int get uniqueViewers => report?.profileSummary.uniqueViewers ?? 0;

  /// Whether profile views are still being collected for this range.
  bool get viewsComing => switch (report?.summaryCards
      .where((card) => card.id == 'profileViews')
      .firstOrNull
      ?.status) {
    UserAnalyticsMetricStatus.ready => false,
    _ => true,
  };

  /// Events attended in each period, oldest first.
  List<(DateTime, int)> get eventsByPeriod => [
    for (final point in report?.trend ?? const <UserAnalyticsTrendPoint>[])
      (point.periodStart, (point.metrics['eventsAttended'] ?? 0).toInt()),
  ];

  /// The most pressing tip this screen shows, or null.
  String? get tip {
    final tips = [
      for (final tip
          in report?.coachingTipRefs ?? const <UserAnalyticsCoachingTipRef>[])
        if (youActivityTips.contains(tip.copyKey)) tip,
    ]..sort((a, b) => a.priority.compareTo(b.priority));
    return tips.firstOrNull?.copyKey;
  }
}
