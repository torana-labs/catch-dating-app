part of 'dashboard_screen_test.dart';

void _dashboardFullHomeShellTests() {
  group('Dashboard full home shell', () {
    testWidgets('keeps the next-up card while attended enrichment is loading', (
      tester,
    ) async {
      final user = buildUser();
      final event = buildEvent(
        id: 'booked-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: _homeOverrides(
            user,
            signedUp: [event],
            attended: const AsyncLoading<List<GuestEventCard>>(),
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(
        find.byKey(const ValueKey<String>('dashboard-home-next')),
        findsOneWidget,
      );
      expect(find.text(event.title), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-after-event')),
        findsNothing,
      );
    });

    testWidgets('keeps the next-up card when attended enrichment fails', (
      tester,
    ) async {
      final user = buildUser();
      final event = buildEvent(
        id: 'booked-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: _homeOverrides(
            user,
            signedUp: [event],
            attended: AsyncError<List<GuestEventCard>>(
              Exception('boom'),
              StackTrace.empty,
            ),
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(
        find.byKey(const ValueKey<String>('dashboard-home-next')),
        findsOneWidget,
      );
      expect(find.text(event.title), findsOneWidget);
      expect(find.text('This didn’t load'), findsNothing);
      expect(find.text('Something went wrong. Try again.'), findsNothing);
    });

    testWidgets('shows the stay-in-touch prompt under the next booking', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 12);
      final user = buildUser();
      final nextEvent = buildEvent(
        id: 'next-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: now.add(const Duration(hours: 7)),
      );
      final attended = buildEvent(
        id: 'swipe-event',
        name: 'Harbour supper club',
        checkedInCount: 1,
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 2)),
      );
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(
              user,
              signedUp: [nextEvent],
              attended: AsyncData(guestEventCardsOf([attended])),
              reviews: AsyncData([
                buildReview(eventId: attended.id, reviewerUserId: user.uid),
              ]),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final next = find.byKey(const ValueKey<String>('dashboard-home-next'));
      final window = find.byKey(
        const ValueKey<String>('dashboard-home-window-swipe-event'),
      );
      expect(next, findsOneWidget);
      expect(find.text('Tonight'), findsOneWidget);
      expect(window, findsOneWidget);
      expect(
        find.text('Stay in touch after Harbour supper club?'),
        findsOneWidget,
      );
      expect(find.textContaining('22 hours left'), findsOneWidget);
      // Reviewed already, so only the window asks for anything.
      expect(find.textContaining('How was'), findsNothing);
      // Board order: the next booking, then the after-event prompts.
      expect(
        tester.getTopLeft(next).dy,
        lessThan(tester.getTopLeft(window).dy),
      );

      await tester.tap(window);
      await _pumpDashboardUi(tester);

      expect(find.text('route: recap swipe-event'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'catch_window',
            AnalyticsParameters.homeAction: 'open_catch_window',
          }),
        ),
      );
    });

    testWidgets('shows both open stay-in-touch windows, closing first on top', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 12);
      final user = buildUser();
      final earlier = buildEvent(
        id: 'closing-first',
        name: 'Closing first',
        checkedInCount: 3,
        startTime: now.subtract(const Duration(hours: 8)),
        endTime: now.subtract(const Duration(hours: 6)),
      );
      final later = buildEvent(
        id: 'closing-later',
        name: 'Closing later',
        checkedInCount: 5,
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 2)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(
              user,
              attended: AsyncData(guestEventCardsOf([later, earlier])),
              reviews: AsyncData([
                buildReview(id: 'r1', eventId: earlier.id),
                buildReview(id: 'r2', eventId: later.id),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final first = find.text('Stay in touch after Closing first?');
      final second = find.text('Stay in touch after Closing later?');
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      expect(
        tester.getTopLeft(first).dy,
        lessThan(tester.getTopLeft(second).dy),
      );
      // Nothing booked still says so above the prompts.
      expect(find.text('Nothing booked yet'), findsOneWidget);
    });

    testWidgets('uses the display name in the greeting header', (tester) async {
      // A common phone width: the next-up card must fit it.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 560);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime(2026, 5, 13, 8);
      final user = buildUser(name: 'Tara Mehra', displayName: 'Tee');
      final nextEvent = buildEvent(
        id: 'next-event',
        bookedCount: 1,
        startTime: now.add(const Duration(hours: 3)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user, signedUp: [nextEvent]),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.text('Morning, Tee'), findsOneWidget);
      expect(find.text('Morning, Tara'), findsNothing);
      // No city on the profile, so the kicker is the date alone.
      expect(find.text('Wednesday 13 May'), findsOneWidget);
      expect(find.textContaining('Mumbai'), findsNothing);
      expect(find.byType(DashboardHomeBody), findsOneWidget);
    });

    testWidgets('puts the city in the kicker when the guest has one', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 8);
      final user = buildUser().copyWith(city: 'mumbai');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user),
            discoverableEventsProvider(
              dashboardNearYouQuery(user, now)!,
            ).overrideWithValue(const AsyncData<List<Event>>([])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      expect(find.text('Wednesday 13 May · Mumbai'), findsOneWidget);
      // An empty near-you read leaves the section out.
      expect(
        find.byKey(const ValueKey<String>('dashboard-home-near-you')),
        findsNothing,
      );
    });

    testWidgets('checks in from the next-up card and celebrates', (
      tester,
    ) async {
      final now = DateTime.now();
      final user = buildUser();
      final event = buildEvent(
        id: 'check-in-event',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: now.add(const Duration(minutes: 5)),
      );
      final events = FakeEventRepository()..fetchedEvent = event;
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user, signedUp: [event]),
            eventRepositoryProvider.overrideWithValue(events),
            eventSuccessRepositoryProvider.overrideWithValue(
              _FakeEventSuccessRepository(),
            ),
            eventCheckInLocationServiceProvider.overrideWithValue(
              const _FakeEventCheckInLocationService(),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final checkIn = find.byKey(DashboardHomeBody.actionKey('checkIn'));
      expect(checkIn, findsOneWidget);
      expect(find.text('Check in'), findsOneWidget);
      expect(find.text('Directions'), findsOneWidget);
      expect(
        find.byKey(DashboardHomeBody.actionKey('viewEvent')),
        findsNothing,
      );

      await tester.tap(checkIn);
      await _completeDashboardVenueSessionScan(tester);
      await _pumpDashboardUi(tester);

      expect(events.selfCheckedInVenueSessionToken, 'signed-venue-session');
      expect(find.text('Checked in.'), findsOneWidget);
      expect(
        reporter.events,
        contains(
          const AnalyticsEventCall(AnalyticsEvents.homeActionTap, {
            AnalyticsParameters.homeModule: 'focus_rail',
            AnalyticsParameters.homeAction: 'check_in',
          }),
        ),
      );
    });

    testWidgets('surfaces self check-in failures inline', (tester) async {
      final now = DateTime.now();
      final user = buildUser();
      final event = buildEvent(
        id: 'check-in-error-event',
        bookedCount: 1,
        startTime: now.add(const Duration(minutes: 5)),
      );
      final events = FakeEventRepository()
        ..selfCheckInError = StateError('Check-in failed');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user, signedUp: [event]),
            eventRepositoryProvider.overrideWithValue(events),
            eventSuccessRepositoryProvider.overrideWithValue(
              _FakeEventSuccessRepository(),
            ),
            eventCheckInLocationServiceProvider.overrideWithValue(
              const _FakeEventCheckInLocationService(),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('checkIn')));
      await _completeDashboardVenueSessionScan(tester);
      await _pumpDashboardUi(tester);

      expect(find.text('Something went wrong. Try again.'), findsWidgets);
      expect(find.text('Try again'), findsNothing);
      expect(
        find.byKey(DashboardHomeBody.actionKey('checkIn')),
        findsOneWidget,
      );
    });

    testWidgets('a check-in that failed at another event is not said here', (
      tester,
    ) async {
      final now = DateTime.now();
      final container = ProviderContainer(
        overrides: [
          dashboardNowProvider.overrideWithValue(now),
          ..._homeOverrides(
            buildUser(),
            signedUp: [
              buildEvent(
                id: 'this-event',
                bookedCount: 1,
                startTime: now.add(const Duration(minutes: 5)),
              ),
            ],
          ),
        ],
      );
      addTearDown(container.dispose);
      final elsewhere = EventBookingController.selfCheckInMutation('other');
      container.listen(elsewhere, (_, _) {});
      await elsewhere
          .run(container, (_) async => throw StateError('Check-in failed'))
          .then((_) {}, onError: (Object _) {});
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );
      await _pumpDashboardUi(tester);
      expect(
        find.byKey(DashboardHomeBody.actionKey('checkIn')),
        findsOneWidget,
      );
      expect(find.byType(CatchLocalizedErrorBanner), findsNothing);
    });

    testWidgets('a dismissed scanner leaves the booking unchecked', (
      tester,
    ) async {
      final now = DateTime.now();
      final user = buildUser();
      final event = buildEvent(
        id: 'check-in-dismissed-event',
        bookedCount: 1,
        startTime: now.add(const Duration(minutes: 5)),
      );
      final events = FakeEventRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(user, signedUp: [event]),
            eventRepositoryProvider.overrideWithValue(events),
            eventCheckInLocationServiceProvider.overrideWithValue(
              const _FakeEventCheckInLocationService(),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('checkIn')));
      await tester.pump();
      expect(find.byType(EventCheckInQrViewport), findsOneWidget);
      Navigator.of(tester.element(find.byType(EventCheckInQrViewport))).pop();
      await _pumpDashboardUi(tester);

      expect(events.selfCheckedInVenueSessionToken, isNull);
      expect(find.text('Try again'), findsNothing);
      expect(
        find.byKey(DashboardHomeBody.actionKey('checkIn')),
        findsOneWidget,
      );
    });

    testWidgets('directions opens the event location externally', (
      tester,
    ) async {
      Uri? launchedUri;
      final user = buildUser();
      final event = buildEvent(
        id: 'directions-event',
        bookedCount: 1,
        startTime: DateTime.now().add(const Duration(hours: 3)),
        startingPointLat: 22.725848,
        startingPointLng: 75.897401,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ..._homeOverrides(user, signedUp: [event]),
            externalUrlLauncherProvider.overrideWithValue((
              uri, {
              LaunchMode mode = LaunchMode.platformDefault,
            }) async {
              launchedUri = uri;
              return true;
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      await tester.tap(find.byKey(DashboardHomeBody.actionKey('directions')));
      await tester.pump();

      expect(launchedUri?.host, 'www.google.com');
      expect(launchedUri?.path, '/maps/dir/');
      expect(
        launchedUri?.queryParameters['destination'],
        '22.725848,75.897401',
      );
    });

    testWidgets('lists the rest of the week under the next booking', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 8);
      final user = buildUser();
      final firstRun = buildEvent(
        id: 'event-focus-first',
        name: 'Lantern quiz night',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 14, 9, 10),
      );
      final secondRun = buildEvent(
        id: 'event-focus-second',
        name: 'Courtyard board games',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 15, 9, 10),
      );
      final nextWeekRun = buildEvent(
        id: 'event-focus-next-week',
        name: 'Rooftop sketch walk',
        bookedCount: 1,
        startTime: DateTime(2026, 5, 25, 9, 10),
      );
      final reporter = RecordingAnalyticsReporter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            _analyticsOverride(reporter),
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(
              user,
              signedUp: [nextWeekRun, secondRun, firstRun],
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _homeRouter(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final next = find.byKey(const ValueKey<String>('dashboard-home-next'));
      final week = find.byKey(const ValueKey<String>('dashboard-home-week'));
      final secondRow = find.byKey(
        const ValueKey<String>('dashboard-home-booking-event-focus-second'),
      );
      expect(
        find.descendant(of: next, matching: find.text('Tomorrow')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: next, matching: find.text(firstRun.title)),
        findsOneWidget,
      );
      expect(week, findsOneWidget);
      expect(find.text('Later this week'), findsOneWidget);
      expect(secondRow, findsOneWidget);
      expect(
        find.descendant(of: secondRow, matching: find.text(secondRun.title)),
        findsOneWidget,
      );
      // Beyond the week, the booking waits in Your plans.
      expect(find.text(nextWeekRun.title), findsNothing);
      expect(tester.getTopLeft(next).dy, lessThan(tester.getTopLeft(week).dy));
      expect(
        tester.getTopLeft(find.text('Your plans')).dy,
        lessThan(tester.getTopLeft(week).dy),
      );

      await tester.tap(secondRow);
      await _pumpDashboardUi(tester);

      expect(
        find.text('route: booking club-1/event-focus-second'),
        findsOneWidget,
      );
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

    testWidgets('asks for stay-in-touch and a review after an attended event', (
      tester,
    ) async {
      final now = DateTime(2026, 5, 13, 12);
      final user = buildUser();
      final attendedRun = buildEvent(
        id: 'attended-event',
        name: 'Harbour supper club',
        checkedInCount: 2,
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 2)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardNowProvider.overrideWithValue(now),
            ..._homeOverrides(
              user,
              attended: AsyncData(guestEventCardsOf([attendedRun])),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );

      await _pumpDashboardUi(tester);

      final prompts = find.byKey(
        const ValueKey<String>('dashboard-home-after-event'),
      );
      expect(prompts, findsOneWidget);
      expect(
        find.descendant(
          of: prompts,
          matching: find.text('Stay in touch after Harbour supper club?'),
        ),
        findsOneWidget,
      );
      final review = find.byKey(
        const ValueKey<String>('dashboard-home-review-attended-event'),
      );
      expect(review, findsOneWidget);
      expect(find.text('How was Harbour supper club?'), findsOneWidget);
      expect(
        find.text('A short review helps the organizer plan the next one'),
        findsOneWidget,
      );
    });
  });
}

Future<void> _completeDashboardVenueSessionScan(WidgetTester tester) async {
  await tester.pump();
  final scanner = tester.widget<EventCheckInQrViewport>(
    find.byType(EventCheckInQrViewport),
  );
  scanner.onResult(
    const EventCheckInQrScan(
      EventCheckInQrScanResult.matchedVenueSession,
      venueSessionToken: 'signed-venue-session',
    ),
  );
}
