import 'package:catch_consumer_app/profile/activity/you_activity_body.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_screen.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_insights/data/user_analytics_repository.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

UserAnalyticsReport report({
  int events = 4,
  int views = 14,
  int viewers = 9,
  int chats = 2,
  UserAnalyticsMetricStatus viewsStatus = UserAnalyticsMetricStatus.ready,
  List<String> tips = const ['keepShowingUp'],
}) => UserAnalyticsReport(
  generatedAt: DateTime(2026, 12, 16),
  summaryCards: [
    UserAnalyticsMetricCard(
      id: 'profileViews',
      label: 'Profile views',
      value: views,
      unit: UserAnalyticsMetricUnit.count,
      status: viewsStatus,
    ),
    const UserAnalyticsMetricCard(
      id: 'caughtYou',
      label: 'Caught you',
      value: 5,
      unit: UserAnalyticsMetricUnit.count,
      status: UserAnalyticsMetricStatus.ready,
    ),
  ],
  trend: [
    UserAnalyticsTrendPoint(
      periodStart: DateTime(2026, 11, 16),
      periodEnd: DateTime(2026, 11, 23),
      metrics: {'eventsAttended': events, 'caughtYou': 5},
    ),
  ],
  connectionSummary: UserAnalyticsConnectionSummary(
    outgoingLikes: 3,
    incomingLikes: 5,
    privateInterestReceived: 1,
    mutualCatches: 2,
    chatsStarted: chats,
    chatMessagesSent: 0,
    followThroughRate: 50,
    eventsAttended: events,
  ),
  profileSummary: UserAnalyticsProfileSummary(
    profileViews: views,
    uniqueViewers: viewers,
    profileDwellSeconds: 0,
    photoImpressions: 0,
    topPhotoId: null,
    activeMinutes: 0,
  ),
  coachingTipRefs: [
    for (final (index, tip) in tips.indexed)
      UserAnalyticsCoachingTipRef(
        id: tip,
        copyKey: tip,
        priority: index + 1,
        metricIds: const [],
      ),
  ],
  dataQuality: const [],
);

class _Repository implements UserAnalyticsRepository {
  _Repository(this.report);

  final UserAnalyticsReport report;
  final queries = <UserAnalyticsQuery>[];

  @override
  Future<UserAnalyticsReport> getUserAnalytics(UserAnalyticsQuery query) async {
    queries.add(query);
    return report;
  }
}

void main() {
  const range = YouActivityRange.month;

  Future<void> pumpBody(
    WidgetTester tester,
    YouActivityState state, {
    ValueChanged<YouActivityRange>? onRange,
    VoidCallback? onRetry,
    VoidCallback? onSeeEvents,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: YouActivityBody(
            state: state,
            onRange: onRange ?? (_) {},
            onRetry: onRetry ?? () {},
            onSeeEvents: onSeeEvents ?? () {},
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  group('YouActivityState', () {
    test('a range without an event is empty', () {
      expect(
        youActivityStateOf(range: range, report: report(events: 0)).status,
        YouActivityStatus.empty,
      );
      expect(
        youActivityStateOf(range: range, report: report()).status,
        YouActivityStatus.content,
      );
      expect(
        youActivityStateOf(range: range).status,
        YouActivityStatus.loading,
      );
      expect(
        youActivityStateOf(range: range, error: StateError('x')).status,
        YouActivityStatus.error,
      );
    });

    test('shows only tips that do not turn on interest from others', () {
      final state = youActivityStateOf(
        range: range,
        report: report(
          tips: ['refreshProfilePrompts', 'startFirstChat', 'keepShowingUp'],
        ),
      );
      expect(state.tip, YouActivityTip.keepShowingUp);
      expect(
        youActivityStateOf(
          range: range,
          report: report(tips: ['startFirstChat']),
        ).tip,
        isNull,
      );
    });

    test('splits a week by day and ninety days by month', () {
      expect(
        youActivityQuery(YouActivityRange.week).granularity,
        UserAnalyticsGranularity.day,
      );
      expect(
        youActivityQuery(YouActivityRange.quarter).rangePreset,
        UserAnalyticsRangePreset.ninetyDays,
      );
      expect(
        youActivityQuery(YouActivityRange.quarter).granularity,
        UserAnalyticsGranularity.month,
      );
      expect(
        youActivityQuery(range).granularity,
        UserAnalyticsGranularity.week,
      );
    });
  });

  testWidgets('shows events, profile views and chats, and no interest', (
    tester,
  ) async {
    await pumpBody(tester, youActivityStateOf(range: range, report: report()));

    expect(find.text('Nights out'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('Profile views'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('From 9 people'), findsOneWidget);
    expect(find.text('Chats started'), findsOneWidget);
    expect(find.text('By week'), findsOneWidget);
    expect(find.byType(CatchBarIndicator), findsOneWidget);
    expect(find.text('Keep showing up'), findsOneWidget);
    for (final word in ['Caught', 'Picked', 'Mutual', 'Follow-through']) {
      expect(find.textContaining(word), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks profile views still coming in', (tester) async {
    await pumpBody(
      tester,
      youActivityStateOf(
        range: range,
        report: report(
          views: 0,
          viewers: 0,
          viewsStatus: UserAnalyticsMetricStatus.partial,
        ),
      ),
    );

    expect(find.text('Still coming in'), findsOneWidget);
    expect(find.textContaining('From'), findsNothing);
  });

  testWidgets('a guest who has been nowhere is shown to the events', (
    tester,
  ) async {
    var opened = 0;
    await pumpBody(
      tester,
      youActivityStateOf(range: range, report: report(events: 0)),
      onSeeEvents: () => opened++,
    );

    expect(find.text('No nights out yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('you-activity-ranges')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('you-activity-see-events')));
    expect(opened, 1);
  });

  testWidgets('an empty range offers the widest one, until it is picked', (
    tester,
  ) async {
    YouActivityRange? picked;
    await pumpBody(
      tester,
      youActivityStateOf(
        range: range,
        report: report(events: 0),
        attendedBefore: true,
      ),
      onRange: (range) => picked = range,
    );

    expect(find.text('No nights out in these dates'), findsOneWidget);
    expect(find.byKey(const ValueKey('you-activity-ranges')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('you-activity-widest-range')));
    expect(picked, YouActivityRange.quarter);

    await pumpBody(
      tester,
      youActivityStateOf(
        range: YouActivityRange.quarter,
        report: report(events: 0),
        attendedBefore: true,
      ),
    );
    expect(find.text('No nights out in these dates'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('you-activity-widest-range')),
      findsNothing,
    );
  });

  testWidgets('a failed read keeps the ranges and tries again', (tester) async {
    var retries = 0;
    await pumpBody(
      tester,
      youActivityStateOf(range: range, error: StateError('offline')),
      onRetry: () => retries++,
    );

    expect(find.text('We couldn’t load your activity'), findsOneWidget);
    expect(find.textContaining('No nights out'), findsNothing);
    expect(find.byKey(const ValueKey('you-activity-ranges')), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('a range chip asks for that range', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository(report());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userAnalyticsRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const YouActivityScreen(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.text('Your activity'), findsOneWidget);
    expect(
      repository.queries.last.rangePreset,
      UserAnalyticsRangePreset.thirtyDays,
    );
    expect(repository.queries.last.granularity, UserAnalyticsGranularity.week);

    await tester.tap(find.byKey(const ValueKey('you-activity-range-week')));
    await pumpFeatureUi(tester);

    expect(
      repository.queries.last.rangePreset,
      UserAnalyticsRangePreset.sevenDays,
    );
    expect(repository.queries.last.granularity, UserAnalyticsGranularity.day);
    expect(find.text('By day'), findsOneWidget);
  });
}
