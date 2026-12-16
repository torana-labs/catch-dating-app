import 'package:catch_consumer_app/profile/activity/you_activity_body.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_state.dart';
import 'package:catch_dating_app/contexts/insights/data/user_analytics_repository.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'preview.dart';

final _week = DateTime(2026, 11, 16);

UserAnalyticsReport _report({
  required int events,
  required int views,
  required int viewers,
  required int chats,
  UserAnalyticsMetricStatus viewsStatus = UserAnalyticsMetricStatus.ready,
  String tip = 'keepShowingUp',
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
  ],
  trend: [
    for (final (week, count) in [(0, 1), (1, 0), (2, 2), (3, events - 3)])
      UserAnalyticsTrendPoint(
        periodStart: _week.add(Duration(days: 7 * week)),
        periodEnd: _week.add(Duration(days: 7 * week + 7)),
        metrics: {'eventsAttended': count < 0 ? 0 : count},
      ),
  ],
  connectionSummary: UserAnalyticsConnectionSummary(
    outgoingLikes: 0,
    incomingLikes: 0,
    privateInterestReceived: 0,
    mutualCatches: 0,
    chatsStarted: chats,
    chatMessagesSent: 0,
    followThroughRate: 0,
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
    UserAnalyticsCoachingTipRef(
      id: tip,
      copyKey: tip,
      priority: 3,
      metricIds: const ['eventsAttended'],
    ),
  ],
  dataQuality: const [],
);

void _ignoreRange(UserAnalyticsRangePreset _) {}

void _ignoreTap() {}

@widgetbook.UseCase(
  name: 'Your activity states',
  type: YouActivityBody,
  path: '[P1 product surfaces]/Profiles/You',
)
Widget youActivityBodyStates(BuildContext context) {
  const range = UserAnalyticsRangePreset.thirtyDays;
  return WidgetbookProfileProfileCatalog(
    title: 'YouActivityBody',
    contractId: 'screen.profile.self.you_activity',
    children: [
      for (final (label, state) in [
        (
          'four events, views counted',
          YouActivityState.of(
            range: range,
            report: _report(events: 4, views: 14, viewers: 9, chats: 2),
          ),
        ),
        (
          'profile views still coming in',
          YouActivityState.of(
            range: range,
            report: _report(
              events: 3,
              views: 0,
              viewers: 0,
              chats: 0,
              viewsStatus: UserAnalyticsMetricStatus.partial,
              tip: 'profileAnalyticsGrowing',
            ),
          ),
        ),
        (
          'no events in the range',
          YouActivityState.of(
            range: range,
            report: _report(
              events: 0,
              views: 0,
              viewers: 0,
              chats: 0,
              tip: 'showUpToEvents',
            ),
          ),
        ),
        (
          'loading',
          const YouActivityState(
            status: YouActivityStatus.loading,
            range: range,
          ),
        ),
        (
          'load error',
          YouActivityState.of(range: range, error: StateError('Failed')),
        ),
      ])
        WidgetbookProfileStateCard(
          label: label,
          child: WidgetbookProfileSectionFrame(
            height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
            child: YouActivityBody(
              state: state,
              onRange: _ignoreRange,
              onRetry: _ignoreTap,
            ),
          ),
        ),
    ],
  );
}
