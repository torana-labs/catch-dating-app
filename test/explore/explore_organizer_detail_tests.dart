part of 'explore_widgets_test.dart';

void _registerExploreOrganizerDetailTests() {
  testWidgets('ExploreCityPicker renders a city pill trigger', (tester) async {
    const hyderabad = CityData(
      name: 'hyderabad',
      label: 'Hyderabad',
      latitude: 17.3850,
      longitude: 78.4867,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: ExploreCityPicker(
              state: ExploreCityPickerState.from(
                selectedCity: hyderabad,
                cities: const [hyderabad],
                cityListLoading: false,
                cityListError: null,
              ),
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.byIcon(CatchIcons.location), findsOneWidget);
    expect(find.text('HYD'), findsNothing);
    expect(find.text('Hyderabad'), findsOneWidget);
    final triggerSize = tester.getSize(find.byType(ExploreCityPicker));
    expect(triggerSize.height, CatchToolbarMetrics.targetExtent);
    expect(triggerSize.width, greaterThan(triggerSize.height));
    expect(triggerSize.width, lessThanOrEqualTo(132));
  });

  testWidgets(
    'ExploreCityPicker changes city and clears the Explore search query',
    (tester) async {
      final container = ProviderContainer(retry: (_, _) => null);
      addTearDown(container.dispose);
      container.read(exploreSearchQueryProvider.notifier).setQuery('asha');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Center(
                child: ExploreCityPicker(
                  state: _testCityPickerState(),
                  onSelected: (city) => container
                      .read(selectedExploreCityProvider.notifier)
                      .setCity(city),
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpOrganizerUi(tester);

      await tester.tap(find.byType(ExploreCityPicker));
      await _pumpOrganizerUi(tester);
      await tester.tap(find.text('Delhi').hitTestable());
      await _pumpOrganizerUi(tester);

      expect(container.read(selectedExploreCityProvider).name, 'delhi');
      expect(container.read(exploreSearchQueryProvider), isEmpty);
    },
  );

  testWidgets('Explore header hides create-club action in consumer app', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: Builder(
              builder: (context) => CustomScrollView(
                slivers: CatchSliverHeader(
                  title: const SizedBox.shrink(),
                  bottomHeight: const CatchLegacyTopBar.primaryRail(
                    title: 'Explore',
                  ).contentHeightFor(context),
                  bottom: _exploreCoverHeader(),
                ).buildSlivers(context),
              ),
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [uidProvider.overrideWith((ref) => Stream.value('host-1'))],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await _pumpOrganizerUi(tester);

    expect(find.byIcon(CatchIcons.add), findsNothing);
    expect(find.text('Create organizer'), findsNothing);
  });

  testWidgets('club index row and avatar chip render club metadata', (
    tester,
  ) async {
    final organizer = buildOrganizer(
      name: 'Night Pacers',
      location: 'in-mp-indore',
      tags: const ['social', 'Indore'],
      imageUrl: 'https://example.com/club-cover.jpg',
      profileImageUrl: 'https://example.com/club-logo.jpg',
      rating: 4.8,
      reviewCount: 12,
      nextEventLabel: 'Race Course Road Main Gate',
    );

    await pumpTestApp(
      tester,
      Column(
        children: [
          Expanded(
            child: OrganizerIndexRow(organizer: organizer, isJoined: true),
          ),
          AvatarChip(organizer: organizer, showLiveBadge: true),
        ],
      ),
      overrides: [uidProvider.overrideWith((ref) => Stream.value('runner-1'))],
    );

    // The index row keeps cover art and rail identity separate:
    // imageUrl is the row thumbnail, profileImageUrl is the avatar-chip image.
    expect(find.text('Night Pacers'), findsNWidgets(2));
    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.text('Social run'), findsOneWidget);
    expect(find.text('BANDRA / INDORE · 1 FOLLOWER'), findsOneWidget);
    expect(find.text('RACE COURSE ROAD MAIN GATE'), findsNothing);
    expect(find.text('4.8'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            _networkImageUrl(widget) == 'https://example.com/club-cover.jpg',
      ),
      findsWidgets,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            _networkImageUrl(widget) == 'https://example.com/club-logo.jpg',
      ),
      findsWidgets,
    );
  });

  testWidgets('OrganizerIndexRow labels joined clubs without host state', (
    tester,
  ) async {
    await pumpTestApp(
      tester,
      OrganizerIndexRow(
        organizer: buildOrganizer(name: 'Host Club'),
        isJoined: true,
      ),
      overrides: [uidProvider.overrideWith((ref) => Stream.value('runner-1'))],
    );

    expect(find.text('You host'), findsNothing);
    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
  });

  testWidgets('metric strip shows its provided values', (tester) async {
    await pumpTestApp(
      tester,
      const Column(
        children: [
          CatchMetricSection(
            items: [
              CatchMetricValue(value: '24', label: 'followers'),
              CatchMetricValue(value: '4.7', label: 'rating'),
              CatchMetricValue(value: '12', label: 'reviews'),
              CatchMetricValue(value: 'JAN 2025', label: 'est.'),
            ],
          ),
        ],
      ),
    );

    expect(find.byType(CatchMetricSection), findsOneWidget);
    expect(find.text('followers'), findsOneWidget);
    expect(find.text('reviews'), findsOneWidget);
    expect(find.text('est.'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('JAN 2025'), findsOneWidget);
    expect(find.text('4.7'), findsOneWidget);
  });

  testWidgets('club index row and avatar chip navigate to detail routes', (
    tester,
  ) async {
    Future<void> pumpRow({
      required String id,
      required Widget Function(BuildContext context, Organizer organizer)
      childBuilder,
    }) async {
      final organizer = buildOrganizer(
        id: id,
        name: 'Club $id',
        imageUrl: 'https://example.com/club.jpg',
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) =>
                Scaffold(body: Center(child: childBuilder(context, organizer))),
          ),
          GoRoute(
            path: '/detail/:organizerId',
            name: Routes.organizerDetailScreen.name,
            builder: (_, state) => Text(
              'Detail ${state.pathParameters['organizerId']}',
              textDirection: TextDirection.ltr,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await _pumpOrganizerUi(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              (widget is OrganizerIndexRow &&
                  widget.organizer.id == organizer.id) ||
              (widget is AvatarChip && widget.organizer.id == organizer.id),
        ),
      );
      await _pumpOrganizerUi(tester);

      expect(find.text('Detail ${organizer.id}'), findsOneWidget);
    }

    await pumpRow(
      id: 'index',
      childBuilder: (context, organizer) => OrganizerIndexRow(
        organizer: organizer,
        isJoined: true,
        onTap: () => context.pushNamed(
          Routes.organizerDetailScreen.name,
          pathParameters: {'organizerId': organizer.id},
          extra: organizer,
        ),
      ),
    );
    await pumpRow(
      id: 'avatar',
      childBuilder: (context, organizer) => AvatarChip(
        organizer: organizer,
        showLiveBadge: true,
        onTap: () => context.pushNamed(
          Routes.organizerDetailScreen.name,
          pathParameters: {'organizerId': organizer.id},
          extra: organizer,
        ),
      ),
    );
  });

  testWidgets(
    'OrganizerIndexRow uses club cover fallback when image is absent',
    (tester) async {
      await pumpTestApp(
        tester,
        OrganizerIndexRow(
          organizer: buildOrganizer(name: 'No Cover Club', area: 'Signal Hill'),
          isJoined: false,
        ),
      );

      expect(find.byType(OrganizerPlaceholderCover), findsWidgets);
      expect(find.text('NC'), findsNothing);
      expect(find.byIcon(CatchIcons.location), findsOneWidget);
      // Index rows use the area/city/member line as the mono meta row; the
      // fallback artwork itself should not add a duplicate footer label.
      expect(find.text('SIGNAL HILL / MUMBAI · 1 FOLLOWER'), findsOneWidget);
    },
  );

  testWidgets('OrganizerIndexRow surfaces directory join failures', (
    tester,
  ) async {
    final fakeRepository = FakeOrganizersRepository()
      ..joinError = StateError('join failed');
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
      ],
    );
    addTearDown(container.dispose);
    final uidSubscription = container.listen(
      uidProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(uidSubscription.close);
    await container.pump();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: Scaffold(
            body: Center(
              child: OrganizerIndexRow(
                organizer: buildOrganizer(id: 'club-fail', name: 'Fail Club'),
                isJoined: false,
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpOrganizerUi(tester);

    await tester.tap(find.widgetWithText(CatchButton, 'Follow'));
    await tester.pump();
    await _pumpOrganizerUi(tester);

    expect(fakeRepository.joinedOrganizerId, isNull);
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });
}
