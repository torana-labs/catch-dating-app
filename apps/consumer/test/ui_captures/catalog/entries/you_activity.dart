// Review captures for Your activity: a range with events, one where profile
// views are still coming in, one without an event, and the first visit, wait and
// failure. Synthetic numbers only.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_screen.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_insights/data/user_analytics_repository.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/member_discovery_fixtures.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;

final youActivityCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'you_activity',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      _report(events: 4, views: 14, viewers: 9, chats: 2),
    ),
    builder: (context) => const YouActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'you_activity_views_coming',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      _report(
        events: 3,
        views: 0,
        viewers: 0,
        chats: 1,
        viewsStatus: UserAnalyticsMetricStatus.partial,
        tip: 'profileAnalyticsGrowing',
      ),
    ),
    builder: (context) => const YouActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'you_activity_empty',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: [
      ..._overrides(_quiet),
      ..._attended([memberDiscoveryEvents.first]),
    ],
    builder: (context) => const YouActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'you_activity_first',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [..._overrides(_quiet), ..._attended(const [])],
    builder: (context) => const YouActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'you_activity_loading',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      userAnalyticsRepositoryProvider.overrideWithValue(
        _PendingAnalytics(Completer<UserAnalyticsReport>()),
      ),
    ],
    builder: (context) => const YouActivityScreen(),
  ),
  ScreenCaptureEntry(
    id: 'you_activity_error',
    routeIds: const <String>['profileScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      userAnalyticsRepositoryProvider.overrideWithValue(
        const _PendingAnalytics(null),
      ),
    ],
    builder: (context) => const YouActivityScreen(),
  ),
];

List<Object> _overrides(UserAnalyticsReport report) => <Object>[
  userAnalyticsRepositoryProvider.overrideWithValue(_CaptureAnalytics(report)),
];

/// The nights out behind a range that has none of its own.
List<Object> _attended(List<Event> events) => <Object>[
  uidProvider.overrideWithValue(const AsyncData<String?>('capture-guest')),
  watchAttendedEventCardsProvider(
    'capture-guest',
  ).overrideWithValue(AsyncData(guestEventCardsOf(events))),
];

final _quiet = _report(
  events: 0,
  views: 0,
  viewers: 0,
  chats: 0,
  tip: 'showUpToEvents',
);

/// Waits for [answer], or refuses the read when there is none.
class _PendingAnalytics implements UserAnalyticsRepository {
  const _PendingAnalytics(this.answer);

  final Completer<UserAnalyticsReport>? answer;

  @override
  Future<UserAnalyticsReport> getUserAnalytics(UserAnalyticsQuery query) =>
      answer?.future ?? Future.error(StateError('Read refused'));
}

class _CaptureAnalytics implements UserAnalyticsRepository {
  const _CaptureAnalytics(this.report);

  final UserAnalyticsReport report;

  @override
  Future<UserAnalyticsReport> getUserAnalytics(
    UserAnalyticsQuery query,
  ) async => report;
}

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
        periodStart: DateTime(2026, 11, 16 + 7 * week),
        periodEnd: DateTime(2026, 11, 23 + 7 * week),
        metrics: {'eventsAttended': events == 0 || count < 0 ? 0 : count},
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
      metricIds: const <String>['eventsAttended'],
    ),
  ],
  dataQuality: const <UserAnalyticsDataQuality>[],
);
