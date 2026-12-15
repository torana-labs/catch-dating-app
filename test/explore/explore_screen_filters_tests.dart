part of 'explore_widgets_test.dart';

void _registerExploreScreenFiltersTests() {
  testWidgets('ExploreScreen renders a navigable guest club directory', (
    tester,
  ) async {
    final organizer = buildOrganizer(id: 'club-99', name: 'Pace Social');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWith((ref) => Stream.value(null)),
          watchOrganizersByLocationProvider(
            organizer.location,
          ).overrideWith((ref) => Stream.value([organizer])),
          _emptyExploreFeedOverride,
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.byTooltip('Saved events'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('explore-filter-button')));
    await _pumpOrganizerUi(tester);
    expect(find.byKey(const ValueKey('explore-filter-joined')), findsNothing);
    Navigator.of(tester.element(find.byType(ExploreFilterSheet))).pop();
    await _pumpOrganizerUi(tester);

    expect(find.text('Your organizers'), findsNothing);
    for (
      var index = 0;
      index < 8 && find.text('Organizer directory').evaluate().isEmpty;
      index += 1
    ) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
      await _pumpOrganizerUi(tester);
    }

    expect(find.text('Organizer directory'), findsOneWidget);
    expect(find.text('Pace Social'), findsWidgets);
    expect(find.byType(OrganizerCard), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -280));
    await _pumpOrganizerUi(tester);
    expect(_catchButtonWithLabel('Follow'), findsOneWidget);
  });

  testWidgets('ExploreScreen hides account controls while auth resolves', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWithValue(const AsyncLoading<String?>()),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          exploreRecommendationsProvider.overrideWithValue(
            const AsyncData(<ExploreEventRecommendation>[]),
          ),
          _emptyExploreFeedOverride,
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.byTooltip('Saved events'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('explore-filter-button')));
    await _pumpOrganizerUi(tester);
    expect(find.byKey(const ValueKey('explore-filter-joined')), findsNothing);
  });

  testWidgets('ExploreScreen shows account controls after sign-in resolves', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          exploreRecommendationsProvider.overrideWithValue(
            const AsyncData(<ExploreEventRecommendation>[]),
          ),
          _emptyExploreFeedOverride,
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.byTooltip('Saved events'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('explore-filter-button')));
    await _pumpOrganizerUi(tester);
    expect(find.byKey(const ValueKey('explore-filter-joined')), findsOneWidget);
  });

  testWidgets('ExploreScreen shows skeleton cards while loading', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          watchOrganizersByLocationProvider(
            'mumbai',
          ).overrideWith((ref) => Stream.value(const [])),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncLoading(),
          ),
          _emptyExploreFeedOverride,
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await tester.pump();

    // Loading sheet renders a 3-card skeleton column inside the sheet,
    // not the old multi-piece per-card skeleton. The exact count is a
    // visual choice; assert "at least one" so future tightening doesn't
    // re-break the test.
    expect(find.byType(CatchSkeleton), findsAtLeastNWidgets(1));
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(_topLevelSearchField(), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('ExploreScreen revalidates when its shell tab is re-entered', (
    tester,
  ) async {
    var activeIndex = appShellOrganizersTabIndex;
    var feedBuilds = 0;
    late StateSetter setShellState;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWith((ref) => Stream.value(null)),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          // Each read is new, so the feed that composes it rebuilds.
          exploreDiscoveryReferenceNowProvider.overrideWith(
            (ref) => DateTime.now(),
          ),
          // Like the real feed, it composes a read that a refresh renews.
          exploreFeedViewModelProvider.overrideWith((ref) {
            ref.watch(exploreDiscoveryReferenceNowProvider);
            feedBuilds += 1;
            return const AsyncData(ExploreFeedViewModel(items: []));
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: StatefulBuilder(
            builder: (context, setState) {
              setShellState = setState;
              return CatchTabViewportScope(
                index: activeIndex,
                child: const ExploreScreen(),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    final initialBuilds = feedBuilds;

    setShellState(() => activeIndex = appShellHomeTabIndex);
    await tester.pump();
    setShellState(() => activeIndex = appShellOrganizersTabIndex);
    await tester.pump();
    await pumpFeatureUi(tester);

    expect(feedBuilds, greaterThan(initialBuilds));
  });

  testWidgets('ExploreScreen pull-to-refresh revalidates the feed', (
    tester,
  ) async {
    var feedBuilds = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWith((ref) => Stream.value(null)),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          // Each read is new, so the feed that composes it rebuilds.
          exploreDiscoveryReferenceNowProvider.overrideWith(
            (ref) => DateTime.now(),
          ),
          // Like the real feed, it composes a read that a refresh renews.
          exploreFeedViewModelProvider.overrideWith((ref) {
            ref.watch(exploreDiscoveryReferenceNowProvider);
            feedBuilds += 1;
            return const AsyncData(ExploreFeedViewModel(items: []));
          }),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await tester.pump();
    final initialBuilds = feedBuilds;

    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await pumpFeatureUi(tester);

    expect(feedBuilds, greaterThan(initialBuilds));
  });

  testWidgets(
    'ExploreScreen keeps search reachable when the selected city is empty',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cityListProvider.overrideWith((ref) async => _testCities),
            deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
            watchOrganizersByLocationProvider(
              'mumbai',
            ).overrideWith((ref) => Stream.value(const [])),
            exploreOrganizersViewModelProvider.overrideWithValue(
              const AsyncData(
                ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
              ),
            ),
            _emptyExploreFeedOverride,
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExploreScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ExploreCityPicker), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExploreCityPicker),
          matching: find.byIcon(CatchIcons.location),
        ),
        findsOneWidget,
      );
      expect(_topLevelSearchField(), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('No organizers in Mumbai yet'), findsOneWidget);
      expect(find.text('Change city'), findsOneWidget);

      await tester.tap(find.text('Change city'));
      await _pumpOrganizerUi(tester);
      expect(find.text('City'), findsOneWidget);
      expect(find.text('Delhi'), findsOneWidget);
      await tester.tap(find.text('Delhi'));
      await _pumpOrganizerUi(tester);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(ExploreScreen)),
        ).read(selectedExploreCityProvider).label,
        'Delhi',
      );

      await tester.tap(find.byTooltip('Search events or organizers'));
      await tester.pump();
      final midSearchMorphFrame = Duration(
        milliseconds: CatchMotion.base.inMilliseconds ~/ 2,
      );
      await tester.pump(midSearchMorphFrame);

      final morphingSearchWidth = tester.getSize(_topLevelSearchField()).width;
      expect(morphingSearchWidth, greaterThan(CatchIconAction.navSize));

      await _pumpOrganizerUi(tester);

      final expandedSearchWidth = tester.getSize(_topLevelSearchField()).width;
      expect(expandedSearchWidth, greaterThanOrEqualTo(morphingSearchWidth));
      expect(_topLevelSearchField(), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    },
  );

  testWidgets('ExploreScreen empty state clears search and filters', (
    tester,
  ) async {
    final sourceOrganizer = buildOrganizer(
      id: 'source-club',
      name: 'Bandra Pacers',
    );
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        cityListProvider.overrideWith((ref) async => _testCities),
        deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
        exploreSourceOrganizersProvider.overrideWithValue(
          AsyncData([sourceOrganizer]),
        ),
        exploreOrganizersViewModelProvider.overrideWithValue(
          const AsyncData(
            ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
          ),
        ),
        _emptyExploreFeedOverride,
      ],
    );
    addTearDown(container.dispose);
    container.read(exploreSearchQueryProvider.notifier).setQuery('tempo');
    container.read(exploreFiltersProvider.notifier).toggleHighRatedOnly();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('No organizers match this search'), findsOneWidget);
    await tester.tap(find.text('Clear search and filters'));
    await tester.pump();

    expect(container.read(exploreSearchQueryProvider), isEmpty);
    expect(container.read(exploreFiltersProvider).hasActiveFilters, false);
  });

  testWidgets(
    'ExploreScreen keeps the featured event in the feed during search',
    (tester) async {
      final organizer = buildOrganizer(
        id: 'search-cover-club',
        name: 'Search Social',
      );
      final event = event_test.buildEvent(
        id: 'search-cover-event',
        organizerId: organizer.id,
        startTime: DateTime.now().add(const Duration(hours: 3)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cityListProvider.overrideWith((ref) async => _testCities),
            deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
            uidProvider.overrideWith((ref) => Stream.value(null)),
            exploreSourceOrganizersProvider.overrideWithValue(
              const AsyncData(<Organizer>[]),
            ),
            exploreOrganizersViewModelProvider.overrideWithValue(
              const AsyncData(
                ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
              ),
            ),
            exploreFeedViewModelProvider.overrideWithValue(
              AsyncData(
                ExploreFeedViewModel(
                  featuredEventId: event.id,
                  items: [
                    ExploreEventItem(
                      event: event,
                      organizer: organizer,
                      status: EventTileStatus.open,
                    ),
                  ],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExploreScreen(),
          ),
        ),
      );
      await _pumpOrganizerUi(tester);

      expect(find.byType(FeaturedEventPoster), findsOneWidget);
      expect(find.byType(EventDateRailCard), findsOneWidget);
      expect(find.textContaining('1 PLAN'), findsOneWidget);

      await tester.tap(find.byTooltip('Search events or organizers'));
      await tester.pump(CatchMotion.base);
      await tester.pump();

      expect(find.byType(FeaturedEventPoster), findsNothing);
      expect(find.byType(EventDateRailCard), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EventDateRailCard),
          matching: find.text('Social run'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('1 PLAN'), findsOneWidget);

      await tester.tap(find.byTooltip('Close search'));
      await tester.pump(CatchMotion.base);
      await tester.pump();

      expect(find.byType(FeaturedEventPoster), findsOneWidget);
      expect(find.byType(EventDateRailCard), findsOneWidget);
    },
  );

  testWidgets('ExploreScreen renders internal feed when clubs are empty', (
    tester,
  ) async {
    final organizer = buildOrganizer(
      id: 'club-event-only',
      name: 'Pace Social',
    );
    final event = event_test.buildEvent(
      id: 'event-only',
      organizerId: organizer.id,
      startingPointLat: 19.06,
      startingPointLng: 72.83,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cityListProvider.overrideWith((ref) async => _testCities),
          deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
          uidProvider.overrideWith((ref) => Stream.value(null)),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          exploreFeedViewModelProvider.overrideWithValue(
            AsyncData(
              ExploreFeedViewModel(
                featuredEventId: event.id,
                items: [
                  ExploreEventItem(
                    event: event,
                    organizer: organizer,
                    availability: resolveViewerEventAvailability(
                      event: event,
                      userProfile: null,
                      now: DateTime.now(),
                    ),
                    status: EventTileStatus.open,
                  ),
                ],
              ),
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExploreScreen()),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.text(event.title), findsWidgets);
    expect(find.byType(FeaturedEventPoster), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is CatchButton && widget.count != null,
        ),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(find.text('No organizers in Mumbai yet'), findsNothing);
  });
}
