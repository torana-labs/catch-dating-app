import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_check_in_location_service.dart';
import 'package:catch_dating_app/contexts/bookings/data/guest_event_cards_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/event_discovery_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/explore_recommendations_repository.dart';
import 'package:catch_dating_app/contexts/events/data/event_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/live/data/event_success_repository.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_plan.dart';
import 'package:catch_dating_app/contexts/messaging/data/activity_notification_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/activity_notification.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/contexts/reviews/data/reviews_repository.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/dashboard/presentation/activity_screen.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_full_view_model.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_home_body.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_screen.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_state.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_view_model.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/activity_section.dart';
import 'package:catch_dating_app/pages/check_in/event_check_in_qr_scanner.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:catch_test_support/dashboard_test_helpers.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_test;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

part 'dashboard_full_home_shell_tests.dart';

final _l10n = AppLocalizationsEn();

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  group('NotificationsListState', () {
    test('groups visible rows with an injected clock', () {
      final now = DateTime(2026, 5, 16, 12);
      final state = buildNotificationsListState(
        l10n: _l10n,
        uid: const AsyncData<String?>('runner-1'),
        notifications: AsyncData<List<ActivityNotification>>([
          _activityNotification(
            id: 'today',
            uid: 'runner-1',
            title: 'Today catch',
            createdAt: DateTime(2026, 5, 16, 10),
          ),
          _activityNotification(
            id: 'yesterday',
            uid: 'runner-1',
            title: 'Yesterday catch',
            createdAt: DateTime(2026, 5, 15, 18),
            readAt: DateTime(2026, 5, 16, 8),
          ),
          _activityNotification(
            id: 'week',
            uid: 'runner-1',
            title: 'This week catch',
            createdAt: DateTime(2026, 5, 12, 9),
          ),
          _activityNotification(
            id: 'earlier',
            uid: 'runner-1',
            title: 'Earlier catch',
            createdAt: DateTime(2026, 5, 1, 9),
          ),
          _activityNotification(
            id: 'hidden-message',
            uid: 'runner-1',
            type: ActivityNotificationType.message,
            title: 'Hidden message',
            createdAt: DateTime(2026, 5, 16, 11),
          ),
        ]),
        now: now,
        markAllReadPending: true,
      );

      final content = state as NotificationsContent;
      expect(content.groups.map((group) => group.label), [
        'Today',
        'Yesterday',
        'This week',
        'Earlier',
      ]);
      expect(content.groups.first.rows.single.title, 'Today catch');
      expect(content.groups.first.rows.single.timeLabel, '2h');
      expect(content.groups.first.rows.single.route, '/chats/match-1');
      expect(content.visibleNotifications, hasLength(4));
      expect(content.unreadNotifications, hasLength(3));
      expect(content.showMarkAllReadAction, isTrue);
      expect(content.canMarkAllRead, isFalse);
      expect(content.markAllReadLabel(_l10n), 'Marking...');
    });
  });

  group('DashboardScreen', () {
    testWidgets('the Activity bell counts unread rows and opens Activity', (
      tester,
    ) async {
      final user = buildUser();
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            ..._homeOverrides(
              user,
              notifications: [
                _activityNotification(id: 'unread-1', uid: user.uid),
                _activityNotification(id: 'unread-2', uid: user.uid),
                _activityNotification(
                  id: 'read',
                  uid: user.uid,
                  readAt: DateTime(2026, 5, 16),
                ),
              ],
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );
      await _pumpDashboardUi(tester);

      final bell = find.byKey(
        const ValueKey<String>('dashboard-home-activity'),
      );
      expect(bell, findsOneWidget);
      expect(tester.widget(bell), isA<CatchIconAction>());
      expect(
        find.descendant(
          of: bell,
          matching: find.byIcon(CatchIcons.notifications),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bell, matching: find.text('2')),
        findsOneWidget,
      );
      expect(find.byTooltip('Activity, 2 new'), findsOneWidget);

      await tester.tap(bell);
      await _pumpDashboardUi(tester);

      expect(find.text('route: notifications'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'header',
            AnalyticsParameters.homeAction: 'notifications',
          }),
        ),
      );
    });

    testWidgets('shows a loading state while booked events are loading', (
      tester,
    ) async {
      final signedUpEventsController =
          StreamController<List<Event>>.broadcast();
      addTearDown(signedUpEventsController.close);

      final user = buildUser();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
            membershipsOverride(user, const []),
            uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
            activityNotificationsOverride(user),
            watchSignedUpEventCardsProvider(user.uid).overrideWith(
              (ref) => signedUpEventsController.stream.map(guestEventCardsOf),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(DashboardHomeLoading), findsOneWidget);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Nothing booked yet'), findsNothing);
    });

    testWidgets('shows an error when booked events fail to load', (
      tester,
    ) async {
      final user = buildUser();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
            membershipsOverride(user, const []),
            uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
            activityNotificationsOverride(user),
            watchSignedUpEventCardsProvider(user.uid).overrideWithValue(
              AsyncError<List<GuestEventCard>>(
                Exception('boom'),
                StackTrace.empty,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await pumpUntilFound(
        tester,
        find.text('Something went wrong. Please try again.'),
      );

      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Nothing booked yet'), findsNothing);
    });

    testWidgets('uses shared offline copy for typed dashboard load failures', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            watchUserProfileProvider.overrideWithValue(
              const AsyncError<UserProfile?>(
                NetworkException(
                  'offline',
                  'No internet connection. Connect to the internet and try again.',
                ),
                StackTrace.empty,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await pumpUntilFound(tester, find.text('Connection issue'));

      expect(find.text('Connection issue'), findsOneWidget);
      expect(
        find.text(
          'We are having trouble connecting. Please check your internet and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Dashboard unavailable'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('shows nothing booked with the find-event action', (
      tester,
    ) async {
      final user = buildUser();

      await tester.pumpWidget(
        ProviderScope(
          overrides: _homeOverrides(user),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final empty = find.byKey(
        const ValueKey<String>('dashboard-home-nothing-booked'),
      );
      expect(empty, findsOneWidget);
      expect(tester.widget(empty), isA<CatchEmptyState>());
      expect(find.text('Nothing booked yet'), findsOneWidget);
      expect(
        find.text(
          'Book something and it shows up here, with the rest of your week.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(DashboardHomeBody.actionKey('findEvent')),
        findsOneWidget,
      );
      expect(find.text('Find something to do'), findsOneWidget);
      // The way into Your plans stays even with nothing booked.
      expect(find.byKey(DashboardHomeBody.actionKey('plans')), findsOneWidget);
    });

    testWidgets('signed-out Home offers the find-event action', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            watchUserProfileProvider.overrideWith(
              (ref) => Stream<UserProfile?>.value(null),
            ),
            uidProvider.overrideWithValue(const AsyncData<String?>(null)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.byType(CatchEmptyState), findsOneWidget);
      expect(find.text("Let's find your first event"), findsWidgets);
      expect(find.text('Find something to do'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-activity')),
        findsNothing,
      );
    });

    testWidgets('logs idle home open, module impression, and CTA tap', (
      tester,
    ) async {
      final user = buildUser();
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [_analyticsOverride(reporter), ..._homeOverrides(user)],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeOpened, {
            AnalyticsParameters.homeState: 'idle',
          }),
        ),
      );
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeModuleImpression, {
            AnalyticsParameters.homeModule: 'idle_cta',
          }),
        ),
      );

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('findEvent')));
      await _pumpDashboardUi(tester);

      expect(find.text('route: explore'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'idle_cta',
            AnalyticsParameters.homeAction: 'find_event',
          }),
        ),
      );
    });

    testWidgets('logs booked, window, near-you and following modules once', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 8);
      final user = buildUser().copyWith(city: 'mumbai');
      final reporter = RecordingAnalyticsReporter();
      final booked = buildEvent(
        id: 'booked-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 13, 19),
      );
      final attended = buildEvent(
        id: 'attended-event',
        name: 'Harbour supper club',
        checkedInCount: 3,
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 2)),
      );
      final nearEvent = buildEvent(
        id: 'near-event',
        organizerId: 'club-2',
        name: 'Rooftop sketch walk',
        startTime: DateTime(2026, 5, 15, 18),
      );
      final followedEvent = buildEvent(
        id: 'followed-event',
        name: 'Courtyard board games',
        startTime: DateTime(2026, 5, 22, 18),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(
              user,
              signedUp: [booked],
              attended: AsyncData(guestEventCardsOf([attended])),
              followedOrganizerIds: const ['club-1'],
              recommendations: AsyncData([
                recommendationCandidate(
                  followedEvent,
                  organizerName: 'Lantern Lane Social',
                ),
              ]),
            ),
            discoverableEventsProvider(
              dashboardNearYouQuery(user, now)!,
            ).overrideWithValue(AsyncData<List<Event>>([nearEvent])),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeOpened, {
            AnalyticsParameters.homeState: 'window_open',
          }),
        ),
      );
      final impressions = [
        for (final call in reporter.events)
          if (call.name == AnalyticsEvents.homeModuleImpression)
            call.parameters?[AnalyticsParameters.homeModule],
      ];
      expect(impressions, [
        'catch_window',
        'focus_rail',
        'near_you',
        'following',
      ]);
      expect(
        reporter.events,
        contains(
          AnalyticsEventCall(AnalyticsEvents.catchWindowImpression, {
            AnalyticsParameters.surface: 'home',
            AnalyticsParameters.eventId: attended.id,
          }),
        ),
      );

      // A rebuild with the same modules logs nothing new.
      final logged = reporter.events.length;
      await tester.pump(const Duration(seconds: 1));
      expect(reporter.events, hasLength(logged));

      final nearCard = find.byKey(
        const ValueKey<String>('dashboard-home-near-you-near-event'),
      );
      await tester.scrollUntilVisible(nearCard, 200);
      expect(
        find.descendant(of: nearCard, matching: find.text(nearEvent.title)),
        findsOneWidget,
      );
      final followedRow = find.byKey(
        const ValueKey<String>('dashboard-home-following-followed-event'),
      );
      await tester.scrollUntilVisible(followedRow, 200);
      expect(
        find.descendant(
          of: followedRow,
          matching: find.text(followedEvent.title),
        ),
        findsOneWidget,
      );

      await tester.tap(followedRow);
      await _pumpDashboardUi(tester);

      expect(find.text('route: event followed-event'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'discover',
            AnalyticsParameters.homeAction: 'view_event',
          }),
        ),
      );
    });

    testWidgets('keeps host tools out of the consumer empty state', (
      tester,
    ) async {
      final now = DateTime.now();
      final user = buildUser(uid: 'host-1');
      final hostedRun = buildEvent(
        id: 'hosted-event',
        organizerId: 'club-host',
        startTime: now.subtract(const Duration(minutes: 5)),
        endTime: now.add(const Duration(minutes: 55)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ..._homeOverrides(user),
            eventRepositoryProvider.overrideWithValue(FakeEventRepository()),
            eventCheckInLocationServiceProvider.overrideWithValue(
              const _FakeEventCheckInLocationService(),
            ),
            ..._dashboardHostOverrides(user, hostedEvents: [hostedRun]),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.text('Nothing booked yet'), findsOneWidget);
      expect(find.byType(DashboardHomeBody), findsOneWidget);
      expect(find.text(hostedRun.title), findsNothing);
      expect(find.text('Host event'), findsNothing);
      expect(find.text('Attendance open'), findsNothing);
      expect(find.text('Take attendance'), findsNothing);
    });

    testWidgets('shows the full dashboard when booked events exist', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 8);
      final user = buildUser(name: 'Tara Mehra', displayName: 'Tee');
      final nextEvent = buildEvent(
        id: 'next-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: now.add(const Duration(hours: 3)),
      );
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user, signedUp: [nextEvent]),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final nextCard = find.byKey(
        const ValueKey<String>('dashboard-home-next'),
      );
      expect(nextCard, findsOneWidget);
      expect(
        find.descendant(of: nextCard, matching: find.text('Today')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: nextCard, matching: find.text(nextEvent.title)),
        findsOneWidget,
      );
      // The organizer name joins the format label once it loads.
      expect(
        find.descendant(
          of: nextCard,
          matching: find.textContaining('Stride Social'),
        ),
        findsOneWidget,
      );
      expect(find.text('Morning, Tee'), findsOneWidget);
      expect(find.text('Morning, Tara'), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(find.byTooltip('Activity'), findsOneWidget);
      expect(find.byKey(DashboardHomeBody.actionKey('checkIn')), findsNothing);

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('viewEvent')));
      await _pumpDashboardUi(tester);

      expect(find.text('route: booking club-1/next-event'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'focus_rail',
            AnalyticsParameters.homeAction: 'view_event',
          }),
        ),
      );
    });

    testWidgets('keeps signed-in idle free of old tab chrome', (tester) async {
      final user = buildUser();

      await tester.pumpWidget(
        ProviderScope(
          overrides: _homeOverrides(
            user,
            notifications: [
              _activityNotification(id: 'unread-1', uid: user.uid),
              _activityNotification(id: 'unread-2', uid: user.uid),
              _activityNotification(
                id: 'read',
                uid: user.uid,
                readAt: DateTime(2026, 5, 16),
              ),
            ],
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Dashboard'), findsNothing);
      expect(find.text('Activity'), findsNothing);
      expect(find.byTooltip('Activity, 2 new'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Nothing booked yet'), findsOneWidget);
    });

    testWidgets('Activity marks all read from the top bar action', (
      tester,
    ) async {
      final notifications = [
        _activityNotification(id: 'unread', uid: 'runner-1'),
        _activityNotification(
          id: 'read',
          uid: 'runner-1',
          readAt: DateTime(2026, 5, 16),
        ),
      ];
      final repository = _FakeActivityNotificationRepository(notifications);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            activityNotificationRepositoryProvider.overrideWithValue(
              repository,
            ),
            watchSignedUpEventCardsProvider(
              'runner-1',
            ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: catchNoticeOverlayBuilder,
            home: const ActivityScreen(),
          ),
        ),
      );
      await _pumpDashboardUi(tester);
      await _pumpDashboardUi(tester);

      expect(find.byType(CatchScreen), findsOneWidget);
      expect(find.text('Activity'), findsOneWidget);
      expect(find.text('You picked each other'), findsNWidgets(2));
      final markAllRead = find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.text('Mark all read'),
      );
      expect(markAllRead, findsOneWidget);
      expect(
        tester.widget<CatchTopBar>(find.byType(CatchTopBar)).action?.label,
        'Mark all read',
      );
      expect(repository.markReadCalls, isEmpty);

      await tester.tap(markAllRead);
      await _pumpDashboardUi(tester);

      expect(repository.markReadCalls, hasLength(1));
      expect(repository.markReadCalls.single.map((item) => item.id), [
        'unread',
      ]);
    });

    testWidgets('Activity row taps open the notification route', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: Routes.notificationsScreen.path,
        routes: [
          GoRoute(
            path: Routes.notificationsScreen.path,
            builder: (_, _) => const ActivityScreen(),
          ),
          GoRoute(
            path: Routes.chatScreen.path,
            builder: (_, state) =>
                Scaffold(body: Text('chat ${state.pathParameters['matchId']}')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            activityNotificationRepositoryProvider.overrideWithValue(
              _FakeActivityNotificationRepository([
                _activityNotification(
                  id: 'match',
                  uid: 'runner-1',
                  title: 'Match catch',
                ),
              ]),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await _pumpDashboardUi(tester);
      await _pumpDashboardUi(tester);

      await tester.tap(find.text('Match catch'));
      await _pumpDashboardUi(tester);

      expect(find.text('chat match-1'), findsOneWidget);
    });

    testWidgets('notifications identity failure is not shown as signed out', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(
              AsyncError<String?>(
                StateError('identity failed'),
                StackTrace.empty,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: catchNoticeOverlayBuilder,
            home: const ActivityScreen(),
          ),
        ),
      );
      await _pumpDashboardUi(tester);

      expect(find.text('Sign in problem'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('No activity yet'), findsNothing);
      expect(find.text('Mark all read'), findsNothing);
    });

    testWidgets('notification row navigation failures show branded feedback', (
      tester,
    ) async {
      final notifications = [
        _activityNotification(
          id: 'deep-link',
          uid: 'runner-1',
          title: 'Deep link catch',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            activityNotificationRepositoryProvider.overrideWithValue(
              _FakeActivityNotificationRepository(notifications),
            ),
            watchSignedUpEventCardsProvider(
              'runner-1',
            ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: catchNoticeOverlayBuilder,
            home: const ActivityScreen(),
          ),
        ),
      );
      await _pumpDashboardUi(tester);
      await _pumpDashboardUi(tester);

      await tester.tap(find.text('Deep link catch'));
      await _pumpDashboardUi(tester);

      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
    });

    testWidgets('notification rows are CatchIndexRow rows', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: NotificationRow(
              title: 'Event starts tomorrow',
              time: '2h',
              body: 'Sundowner 5K meets at the harbour steps.',
              unread: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      final row = tester.widget<CatchIndexRow>(find.byType(CatchIndexRow));
      expect(row.title, 'Event starts tomorrow');
      expect(row.body, 'Sundowner 5K meets at the harbour steps.');
      expect(row.value, '2h');
      expect(row.icon, CatchIcons.notifications);
      expect(row.iconTone, CatchIndexRowTone.neutral);
      expect(row.emphasis, CatchIndexRowEmphasis.unread);
      expect(row.onTap, isNotNull);
      expect(find.byType(CatchField), findsNothing);
      expect(find.text('Event starts tomorrow'), findsOneWidget);
      expect(
        find.text('Sundowner 5K meets at the harbour steps.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Event starts tomorrow'));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('read rows without a body stay regular and drop the body', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: NotificationRow(
              type: ActivityNotificationType.eventCancelled,
              title: 'Event cancelled',
              body: '  ',
            ),
          ),
        ),
      );

      final row = tester.widget<CatchIndexRow>(find.byType(CatchIndexRow));
      expect(row.body, isNull);
      expect(row.value, isNull);
      expect(row.emphasis, CatchIndexRowEmphasis.regular);
      expect(row.iconTone, CatchIndexRowTone.danger);
      expect(row.onTap, isNull);
    });

    testWidgets('notifications screen renders grouped notification rows', (
      tester,
    ) async {
      final current = DateTime.now();
      final now = DateTime(current.year, current.month, current.day, 12);
      final today = _activityNotification(
        id: 'today',
        uid: 'runner-1',
        title: 'Booked: Doubles ladder + drinks',
        body: 'Sun 22 Jun · 9:00 AM · Lantern Lane courts, Court 2.',
        createdAt: now,
      );
      final yesterday = _activityNotification(
        id: 'yesterday',
        uid: 'runner-1',
        type: ActivityNotificationType.waitlistPromotion,
        title: 'A spot opened up',
        body: "You're off the waitlist for Saturday's Sundowner 5K.",
        createdAt: now.subtract(const Duration(days: 1)),
        readAt: now,
      );
      final thisWeek = _activityNotification(
        id: 'this-week',
        uid: 'runner-1',
        type: ActivityNotificationType.eventUpdated,
        title: 'Start time moved to 6:45 AM',
        body: 'Sundowner 5K now starts 15 min later. Same spot.',
        createdAt: now.subtract(const Duration(days: 3)),
        readAt: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            watchActivityNotificationsProvider('runner-1').overrideWithValue(
              AsyncData<List<ActivityNotification>>([
                thisWeek,
                today,
                yesterday,
              ]),
            ),
            watchSignedUpEventCardsProvider(
              'runner-1',
            ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ActivityScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.text('Activity'), findsOneWidget);
      expect(_sectionTitle('Today'), findsOneWidget);
      expect(find.text(today.title), findsOneWidget);
      expect(find.text(today.body), findsOneWidget);

      await tester.scrollUntilVisible(find.text(yesterday.title), 120);
      expect(_sectionTitle('Yesterday'), findsOneWidget);
      expect(find.text(yesterday.title), findsOneWidget);

      await tester.scrollUntilVisible(find.text(thisWeek.title), 120);
      expect(_sectionTitle('This week'), findsOneWidget);
      expect(find.text(thisWeek.title), findsOneWidget);
      expect(find.byType(NotificationRow), findsNWidgets(3));
      expect(find.text('Upcoming events'), findsNothing);
      expect(find.text('Recent updates'), findsNothing);
      expect(find.text('Catch'), findsNothing);

      final rows = tester
          .widgetList<NotificationRow>(find.byType(NotificationRow))
          .toList();
      expect(rows.map((row) => row.title), [
        today.title,
        yesterday.title,
        thisWeek.title,
      ]);
      expect(rows.map((row) => row.unread), [true, false, false]);
      expect(rows.map((row) => row.type), [
        ActivityNotificationType.match,
        ActivityNotificationType.waitlistPromotion,
        ActivityNotificationType.eventUpdated,
      ]);
    });
  });

  _dashboardFullHomeShellTests();
}

/// A section title, whether the section sets it in capitals or not.
Finder _sectionTitle(String title) => find.byWidgetPredicate((widget) {
  final text = switch (widget) {
    Text(:final data?) => data,
    Text(:final textSpan?) => textSpan.toPlainText(),
    _ => null,
  };
  return text != null && text.toLowerCase() == title.toLowerCase();
});

Override _analyticsOverride(RecordingAnalyticsReporter reporter) =>
    appAnalyticsProvider.overrideWithValue(
      AppAnalytics(reporter: reporter, shouldCollect: true),
    );

/// Everything a signed-in Home reads, with [signedUp] booked and nothing
/// else unless given.
List<Override> _homeOverrides(
  UserProfile user, {
  List<Event> signedUp = const [],
  AsyncValue<List<GuestEventCard>> attended = const AsyncData(
    <GuestEventCard>[],
  ),
  AsyncValue<List<Review>> reviews = const AsyncData<List<Review>>([]),
  List<String> followedOrganizerIds = const [],
  AsyncValue<List<ExploreEventRecommendationCandidate>> recommendations =
      noRecommendationCandidates,
  List<ActivityNotification> notifications = const [],
}) {
  return [
    watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
    uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
    membershipsOverride(user, followedOrganizerIds) as Override,
    activityNotificationsOverride(user, notifications) as Override,
    watchSignedUpEventCardsProvider(
      user.uid,
    ).overrideWithValue(AsyncData(guestEventCardsOf(signedUp))),
    watchAttendedEventCardsProvider(user.uid).overrideWithValue(attended),
    watchReviewsByUserProvider(user.uid).overrideWithValue(reviews),
    if (followedOrganizerIds.isNotEmpty)
      exploreRecommendedEventsProvider(
        recommendationsQueryFor(user.uid, [...followedOrganizerIds]..sort()),
      ).overrideWithValue(recommendations),
    organizersRepositoryProvider.overrideWith(
      (ref) =>
          organizer_test.FakeOrganizersRepository()
            ..organizersById['club-1'] = buildOrganizer(),
    ),
  ];
}

/// Home with stand-in screens for everywhere it navigates to.
GoRouter _homeRouter() {
  Widget stub(String label) => Scaffold(body: Text('route: $label'));
  return GoRouter(
    initialLocation: Routes.dashboardScreen.path,
    routes: [
      GoRoute(
        path: Routes.dashboardScreen.path,
        name: Routes.dashboardScreen.name,
        builder: (_, _) => const DashboardScreen(),
      ),
      GoRoute(
        path: Routes.exploreScreen.path,
        builder: (_, _) => stub('explore'),
      ),
      GoRoute(
        path: Routes.notificationsScreen.path,
        name: Routes.notificationsScreen.name,
        builder: (_, _) => stub('notifications'),
      ),
      GoRoute(
        path: Routes.profileScreen.path,
        builder: (_, _) => stub('profile'),
      ),
      GoRoute(
        path: Routes.dashboardEventDetailScreen.path,
        name: Routes.dashboardEventDetailScreen.name,
        builder: (_, state) => stub(
          'booking ${state.pathParameters['organizerId']}/'
          '${state.pathParameters['eventId']}',
        ),
      ),
      GoRoute(
        path: Routes.eventDetailScreen.path,
        name: Routes.eventDetailScreen.name,
        builder: (_, state) => stub('event ${state.pathParameters['eventId']}'),
      ),
      GoRoute(
        path: Routes.eventChatScreen.path,
        name: Routes.eventChatScreen.name,
        builder: (_, state) => stub('chat ${state.pathParameters['eventId']}'),
      ),
      GoRoute(
        path: Routes.eventRecapScreen.path,
        name: Routes.eventRecapScreen.name,
        builder: (_, state) => stub('recap ${state.pathParameters['eventId']}'),
      ),
    ],
  );
}

class _FakeEventCheckInLocationService implements EventCheckInLocationService {
  const _FakeEventCheckInLocationService();

  @override
  Future<EventCheckInLocation> getCurrentLocation() async {
    return const EventCheckInLocation(latitude: 19.07, longitude: 72.87);
  }
}

class _FakeEventSuccessRepository extends Fake
    implements EventSuccessRepository {
  @override
  Future<EventSuccessPlan?> fetchPlan(String eventId) async => null;
}

class _FakeActivityNotificationRepository extends Fake
    implements ActivityNotificationRepository {
  _FakeActivityNotificationRepository(this.notifications);

  final List<ActivityNotification> notifications;
  final List<List<ActivityNotification>> markReadCalls = [];

  @override
  Stream<List<ActivityNotification>> watchActivity({
    required String uid,
    int limit = 50,
  }) => Stream.value(notifications);

  @override
  Future<void> markAllRead({
    required String uid,
    required Iterable<ActivityNotification> notifications,
  }) async {
    markReadCalls.add(notifications.toList(growable: false));
  }
}

ActivityNotification _activityNotification({
  required String id,
  required String uid,
  ActivityNotificationType type = ActivityNotificationType.match,
  String title = 'You picked each other',
  String body = 'You and Runner Two matched. Say hi!',
  String? organizerId,
  String? postId,
  String? eventId,
  DateTime? createdAt,
  DateTime? readAt,
}) {
  return ActivityNotification(
    id: id,
    uid: uid,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt ?? DateTime(2026, 5, 16, 10),
    readAt: readAt,
    matchId: type == ActivityNotificationType.match ? 'match-1' : null,
    eventId: eventId,
    organizerId: organizerId,
    postId: postId,
  );
}

Future<void> _pumpDashboardUi(WidgetTester tester) async {
  await pumpFeatureUi(tester);
}

/// Hosted organizers and events, so a test can prove Home leaves host tools
/// out even when the guest hosts.
List<Override> _dashboardHostOverrides(
  UserProfile user, {
  String hostedOrganizerId = 'club-host',
  List<Event> hostedEvents = const [],
}) {
  final hostedOrganizers = hostedEvents.isEmpty
      ? const <Organizer>[]
      : [buildOrganizer(id: hostedOrganizerId, hostUserId: user.uid)];

  return [
    watchOrganizersHostedByProvider(
      user.uid,
    ).overrideWithValue(AsyncData(hostedOrganizers)),
    watchOrganizersOwnedByProvider(
      user.uid,
    ).overrideWithValue(const AsyncData<List<Organizer>>([])),
    if (hostedEvents.isNotEmpty)
      watchEventsForOrganizerProvider(
        hostedOrganizerId,
      ).overrideWithValue(AsyncData<List<Event>>(hostedEvents)),
  ];
}
