// Riverpod reports the shared test-root ProviderScope overrides from the
// library entrypoint against a part file chosen by offset, so the adjacent
// entrypoint ignores cannot attach to the remapped diagnostics. Every part of
// this library carries the ignore so moving imports cannot strand it.
// ignore_for_file: riverpod_lint/scoped_providers_should_specify_dependencies

part of 'profile_widgets_test.dart';

void _registerProfileShellLayoutTests() {
  testWidgets('Profile settings button routes to account settings', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: Routes.profileScreen.path,
      routes: [
        GoRoute(
          path: Routes.profileScreen.path,
          name: Routes.profileScreen.name,
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: Routes.settingsScreen.path,
          name: Routes.settingsScreen.name,
          builder: (context, state) =>
              const Scaffold(body: Text('Settings route reached')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData<String?>(null)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(_profilePreviewScrollFixture()),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Settings'));
    await pumpFeatureUi(tester);

    expect(find.text('Settings route reached'), findsOneWidget);
  });

  testWidgets('ProfileEditScreen surfaces profile photo upload failures', (
    tester,
  ) async {
    final user = buildUser();
    final repository = FakeProfileEditUserProfileRepository()
      ..latestProfile = user;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(user),
          ),
          userProfileRepositoryProvider.overrideWithValue(repository),
          imageUploadRepositoryProvider.overrideWithValue(
            _FailingProfileImageUploadRepository(),
          ),
          errorLoggerProvider.overrideWithValue(_SilentErrorLogger()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          home: const _ProfileUploadFailureSeeder(),
        ),
      ),
    );

    await pumpFeatureUi(tester);
    await pumpFeatureUi(tester);

    expect(
      find.text(
        'We are having trouble connecting. Please check your internet and try again.',
      ),
      findsOneWidget,
    );
    expect(find.byType(CatchLoadingIndicator), findsNothing);
  });

  testWidgets('profile info field wraps long values without overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: CatchField.nav(
                copy: catchFieldCopy(AppLocalizationsEn()),
                icon: CatchIcons.email,
                title: 'Email',
                body: 'averylongemailaddress@examplecatchdatingapp.com',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.text('averylongemailaddress@examplecatchdatingapp.com'),
      findsOneWidget,
    );
  });

  testWidgets('ProfileTab derives consistent empty editable-row copy', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1080, 2200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = buildUser(email: '').copyWith(phoneNumber: '+919876543210');

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ProfileTabBody(
              user: user,
              uploadState: const PhotoUploadState(),
              builder: (context, children) => ListView(
                key: const ValueKey('profile-tab-scroll-view'),
                padding: CatchInsets.pageBody.copyWith(left: 0, right: 0),
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await _dragProfileTabUntilVisible(tester, find.text('+919876543210'));
    expect(find.text('+919876543210'), findsOneWidget);

    for (final (label, emptyValue) in [
      ('Email', 'Add email'),
      ('Instagram', 'Add instagram'),
      ('Job title', 'Add job title'),
      ('Company', 'Add company'),
    ]) {
      final tile = _profileInfoTile(label);
      await _dragProfileTabUntilVisible(tester, tile);
      expect(
        find.descendant(
          of: tile,
          matching: find.textContaining(emptyValue, findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text(label)),
        findsNothing,
      );
      expect(find.text('+ $label'), findsNothing);
    }

    final workoutTile = _profileInfoTile('Workout');
    await _dragProfileTabUntilVisible(tester, workoutTile);
    expect(
      find.descendant(
        of: workoutTile,
        matching: find.textContaining('Add workout', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(find.text('+ Workout'), findsNothing);
  });
}
