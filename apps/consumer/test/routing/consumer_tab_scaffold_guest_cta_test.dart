import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_consumer_app/routing/shell/consumer_tab_scaffold.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_participation_repository.dart';
import 'package:catch_dating_app/contexts/messaging/data/event_chat_repository.dart';
import 'package:catch_dating_app/pages/frame/routing/router_frame.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/firebase/push_installation_store.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/empty_event_chat_repository.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  testWidgets('guest app shell waits for auth before showing phone CTA', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: Routes.exploreScreen.path,
      routes: [
        GoRoute(
          path: Routes.authScreen.path,
          builder: (_, _) =>
              const Text('Auth', textDirection: TextDirection.ltr),
        ),
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) =>
              ConsumerTabScaffold(navigationShell: navigationShell),
          branches: [
            _branch(Routes.dashboardScreen.path, 'Home'),
            _branch(Routes.exploreScreen.path, 'Explore'),
            _branch(Routes.matchesListScreen.path, 'Chats'),
            _branch(Routes.profileScreen.path, 'Profile'),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncLoading<String?>()),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          appConnectivityProvider.overrideWith(
            (ref) => Stream.value(const [ConnectivityResult.wifi]),
          ),
          appAnalyticsProvider.overrideWithValue(
            AppAnalytics(
              reporter: _NoOpAnalyticsReporter(),
              shouldCollect: false,
            ),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pump();

    expect(find.text('Continue with phone'), findsNothing);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Catches'), findsNothing);
    expect(find.text('Chats'), findsNothing);
    expect(find.text('Profile'), findsNothing);
  });

  testWidgets('guest app shell shows phone CTA without tab destinations', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: Routes.exploreScreen.path,
      routes: [
        GoRoute(
          path: Routes.authScreen.path,
          builder: (_, state) => Text(
            'Auth ${state.uri.queryParameters['from']}',
            textDirection: TextDirection.ltr,
          ),
        ),
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) =>
              ConsumerTabScaffold(navigationShell: navigationShell),
          branches: [
            _branch(Routes.dashboardScreen.path, 'Home'),
            _branch(Routes.exploreScreen.path, 'Explore'),
            _branch(Routes.matchesListScreen.path, 'Chats'),
            _branch(Routes.profileScreen.path, 'Profile'),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(null)),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          appConnectivityProvider.overrideWith(
            (ref) => Stream.value(const [ConnectivityResult.wifi]),
          ),
          appAnalyticsProvider.overrideWithValue(
            AppAnalytics(
              reporter: _NoOpAnalyticsReporter(),
              shouldCollect: false,
            ),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Continue with phone'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Catches'), findsNothing);
    expect(find.text('Chats'), findsNothing);
    expect(find.text('Profile'), findsNothing);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.anchored,
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 318);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(find.text('Continue with phone'), findsNothing);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.none,
    );
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomOverlayInset,
      0,
    );

    tester.view.resetViewInsets();
    await tester.pump();
    expect(find.text('Continue with phone'), findsOneWidget);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.anchored,
    );

    await tester.tap(find.text('Continue with phone'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Auth /organizers'), findsOneWidget);
  });

  testWidgets('authenticated app shell loads Chats and Profile branches', (
    tester,
  ) async {
    // A phone: from 600 px the shell moves the navigation to a rail.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    AppConfig.configureEntrypointRole(AppRole.consumer);
    final router = GoRouter(
      initialLocation: Routes.dashboardScreen.path,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) =>
              ConsumerTabScaffold(navigationShell: navigationShell),
          branches: [
            _branch(Routes.dashboardScreen.path, 'Home screen loaded'),
            _branch(Routes.exploreScreen.path, 'Explore screen loaded'),
            _branch(Routes.matchesListScreen.path, 'Chats screen loaded'),
            _branch(Routes.profileScreen.path, 'Profile screen loaded'),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          appShellFcmInitializationProvider(
            'runner-1',
            router,
          ).overrideWith((ref) async {}),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value(const [])),
          watchEventParticipationsForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value(const [])),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          appConnectivityProvider.overrideWith(
            (ref) => Stream.value(const [ConnectivityResult.wifi]),
          ),
          appAnalyticsProvider.overrideWithValue(
            AppAnalytics(
              reporter: _NoOpAnalyticsReporter(),
              shouldCollect: false,
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Home screen loaded'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(RegExp('Chats')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Chats screen loaded'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('You'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Profile screen loaded'), findsOneWidget);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.anchored,
    );
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomOverlayInset,
      0,
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 318);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(find.byKey(AppShellKeys.navigationBar), findsNothing);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.none,
    );
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomOverlayInset,
      0,
    );

    tester.view.resetViewInsets();
    await tester.pump();
    expect(find.byKey(AppShellKeys.navigationBar), findsOneWidget);
    expect(
      tester
          .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
          .bottomBarPlacement,
      CatchTabViewportScopePlacement.anchored,
    );
  });

  testWidgets(
    'FCM completion does not rebuild the keyed consumer navigation shell',
    (tester) async {
      AppConfig.configureEntrypointRole(AppRole.consumer);
      final initialization = Completer<void>();
      var initializationStarted = false;
      final router = GoRouter(
        initialLocation: Routes.dashboardScreen.path,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, navigationShell) =>
                ConsumerTabScaffold(navigationShell: navigationShell),
            branches: [
              _branch(Routes.dashboardScreen.path, 'Home screen loaded'),
              _branch(Routes.exploreScreen.path, 'Explore screen loaded'),
              _branch(Routes.matchesListScreen.path, 'Chats screen loaded'),
              _branch(Routes.profileScreen.path, 'Profile screen loaded'),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWithValue(const AsyncData<String?>('runner-1')),
            appShellFcmInitializationProvider('runner-1', router).overrideWith((
              ref,
            ) async {
              initializationStarted = true;
              await initialization.future;
            }),
            totalUnreadCountProvider('runner-1').overrideWith((ref) => 0),
            watchEventParticipationsForUserProvider(
              'runner-1',
            ).overrideWith((ref) => const Stream.empty()),
            watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
            appConnectivityProvider.overrideWithValue(
              const AsyncData<List<ConnectivityResult>>([
                ConnectivityResult.wifi,
              ]),
            ),
            appAnalyticsProvider.overrideWithValue(
              AppAnalytics(
                reporter: _NoOpAnalyticsReporter(),
                shouldCollect: false,
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();

      expect(initializationStarted, isTrue);
      expect(find.text('Home screen loaded'), findsOneWidget);
      final scaffoldBefore = tester.widget<CatchAppShell>(
        find.byType(CatchAppShell),
      );
      final shellElementBefore = tester.element(
        find.byType(StatefulNavigationShell),
      );

      initialization.complete();
      await tester.pump();

      expect(
        tester.widget<CatchAppShell>(find.byType(CatchAppShell)),
        same(scaffoldBefore),
      );
      expect(
        tester.element(find.byType(StatefulNavigationShell)),
        same(shellElementBefore),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('authenticated iOS shell overlays the floating tab bar', (
    tester,
  ) async {
    // A phone: from 600 px the shell moves the navigation to a rail.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    AppConfig.configureEntrypointRole(AppRole.consumer);
    final previousPlatformOverride = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final editorController = TextEditingController(text: 'Runner');
    final editorFocusNode = FocusNode();
    addTearDown(editorController.dispose);
    addTearDown(editorFocusNode.dispose);
    try {
      final router = GoRouter(
        initialLocation: Routes.dashboardScreen.path,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, navigationShell) =>
                ConsumerTabScaffold(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: Routes.dashboardScreen.path,
                    builder: (_, _) => Scaffold(
                      body: TextField(
                        key: const ValueKey('shell-focus-continuity-editor'),
                        controller: editorController,
                        focusNode: editorFocusNode,
                      ),
                    ),
                  ),
                ],
              ),
              _branch(Routes.exploreScreen.path, 'Explore screen loaded'),
              _branch(Routes.matchesListScreen.path, 'Chats screen loaded'),
              _branch(Routes.profileScreen.path, 'Profile screen loaded'),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _authenticatedShellProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('catch_tab_bar.floating_chrome')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomOverlayInset,
        greaterThan(0),
      );
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomBarPlacement,
        CatchTabViewportScopePlacement.floating,
      );

      final editor = find.byKey(
        const ValueKey('shell-focus-continuity-editor'),
      );
      await tester.tap(editor);
      await tester.pump();
      editorController
        ..text = 'Runner One'
        ..selection = const TextSelection.collapsed(offset: 6);
      final editorElement = tester.element(editor);

      // Focus with zero viewInsets models a hardware keyboard.
      expect(tester.view.viewInsets.bottom, 0);
      expect(find.byKey(AppShellKeys.navigationBar), findsOneWidget);
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomBarPlacement,
        CatchTabViewportScopePlacement.floating,
      );

      tester.view.viewInsets = const FakeViewPadding(bottom: 318);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(find.byKey(AppShellKeys.navigationBar), findsNothing);
      expect(tester.element(editor), same(editorElement));
      expect(editorFocusNode.hasFocus, isTrue);
      expect(editorController.text, 'Runner One');
      expect(
        editorController.selection,
        const TextSelection.collapsed(offset: 6),
      );
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomOverlayInset,
        0,
      );
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomBarPlacement,
        CatchTabViewportScopePlacement.none,
      );

      tester.view.resetViewInsets();
      await tester.pump();
      expect(find.byKey(AppShellKeys.navigationBar), findsOneWidget);
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomOverlayInset,
        greaterThan(0),
      );
      expect(
        tester
            .widget<CatchTabViewportScope>(find.byType(CatchTabViewportScope))
            .bottomBarPlacement,
        CatchTabViewportScopePlacement.floating,
      );
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatformOverride;
    }
  });

  testWidgets('production router opens Chats for social-ready users', (
    tester,
  ) async {
    await _pumpProductionRouter(
      tester,
      initialLocation: Routes.matchesListScreen.path,
    );

    expect(find.byType(ChatsListScreen), findsOneWidget);
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.text('Continue with phone'), findsNothing);
  });

  testWidgets('production router opens Profile for social-ready users', (
    tester,
  ) async {
    await _pumpProductionRouter(
      tester,
      initialLocation: Routes.profileScreen.path,
    );

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('you-screen')), findsOneWidget);
    expect(find.text('Continue with phone'), findsNothing);
  });

  testWidgets(
    'the signed-in shell takes its navigation place from the window',
    (tester) async {
      // The app has no CatchRoot above the shell, so the shell must read the
      // window itself: a bottom bar on phones, a rail on tablets and a sidebar
      // on wide windows.
      AppConfig.configureEntrypointRole(AppRole.consumer);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final router = GoRouter(
        initialLocation: Routes.dashboardScreen.path,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, navigationShell) =>
                ConsumerTabScaffold(navigationShell: navigationShell),
            branches: [
              _branch(Routes.dashboardScreen.path, 'Home screen loaded'),
              _branch(Routes.exploreScreen.path, 'Explore screen loaded'),
              _branch(Routes.matchesListScreen.path, 'Chats screen loaded'),
              _branch(Routes.profileScreen.path, 'Profile screen loaded'),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        _authenticatedShellProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      for (final (width, placement) in [
        (393.0, CatchTabBarPlacement.bottom),
        (720.0, CatchTabBarPlacement.rail),
        (1180.0, CatchTabBarPlacement.sidebar),
      ]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pump();
        await tester.pump();
        expect(
          tester
              .widget<CatchShellScope>(find.byType(CatchShellScope))
              .data
              .navigationPlacement,
          placement,
          reason: '$width px window',
        );
      }
    },
  );
}

StatefulShellBranch _branch(String path, String label) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Text(label)),
      ),
    ],
  );
}

Future<void> _pumpProductionRouter(
  WidgetTester tester, {
  required String initialLocation,
}) async {
  AppConfig.configureEntrypointRole(AppRole.consumer);

  await tester.pumpWidget(
    _authenticatedShellProviderScope(
      initialLocation: initialLocation,
      child: const _ProductionRouterApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Widget _authenticatedShellProviderScope({
  required Widget child,
  String? initialLocation,
}) {
  final user = buildSocialReadyUser(name: 'Runner One');

  return UncontrolledProviderScope(
    container: ProviderContainer(
      overrides: [
        if (initialLocation != null)
          initialAppLocationProvider.overrideWith((ref) => initialLocation),
        // ignore: scoped_providers_should_specify_dependencies
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        fcmServiceProvider.overrideWithValue(_UnsupportedFcmService()),
        eventChatRepositoryProvider.overrideWithValue(
          EmptyEventChatRepository(),
        ),
        eventChatDirectoryProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        // ignore: scoped_providers_should_specify_dependencies
        watchMatchesForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
        // ignore: scoped_providers_should_specify_dependencies
        watchEventParticipationsForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
        // ignore: scoped_providers_should_specify_dependencies
        watchSavedEventsForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
        // ignore: scoped_providers_should_specify_dependencies
        watchPaymentsForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
        // ignore: scoped_providers_should_specify_dependencies
        watchMyHostMembershipsProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
        // ignore: scoped_providers_should_specify_dependencies
        watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
        // ignore: scoped_providers_should_specify_dependencies
        appConnectivityProvider.overrideWith(
          (ref) => Stream.value(const [ConnectivityResult.wifi]),
        ),
        // ignore: scoped_providers_should_specify_dependencies
        appAnalyticsProvider.overrideWithValue(
          AppAnalytics(
            reporter: _NoOpAnalyticsReporter(),
            shouldCollect: false,
          ),
        ),
      ],
    ),
    child: child,
  );
}

class _ProductionRouterApp extends ConsumerWidget {
  const _ProductionRouterApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      theme: AppTheme.light,
      routerConfig: ref.watch(consumerGoRouterProvider),
    );
  }
}

final class _NoOpAnalyticsReporter implements AnalyticsReporter {
  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {}

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

class _UnsupportedFcmService extends FcmService {
  _UnsupportedFcmService()
    : super(
        PushInstallationStore(FakeFirebaseFirestore()),
        ErrorLogger.silent(),
      );

  @override
  bool get isSupportedPlatform => false;
}
