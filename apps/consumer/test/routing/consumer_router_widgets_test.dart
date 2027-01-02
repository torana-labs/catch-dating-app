import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_consumer_app/home/notification_route_util.dart';
import 'package:catch_consumer_app/memberships/my_memberships_screen.dart';
import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/payments/payment_history_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_screen.dart';
import 'package:catch_consumer_app/payments/payment_return_view_model.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart' as app_router;
import 'package:catch_consumer_app/settings/settings_screen.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/frame/routing/route_not_found_screen.dart';
import 'package:catch_pages/frame/routing/router_frame.dart' as app_router;
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/onboarding_draft_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/app_shell/app_shell_test_fakes.dart'
    show UnsupportedTestFcmService;
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart'
    as onboarding_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// The guest router's own route behaviour; moves with consumer_router into
// apps/consumer (R2b, #2373).

class _ControlledProfileRepository
    extends onboarding_helpers.FakeOnboardingUserProfileRepository {
  final reads = <String?>[];
  final attempts = <StreamController<UserProfile?>>[];

  @override
  Stream<UserProfile?> watchUserProfile({required String? uid}) {
    reads.add(uid);
    final attempt = StreamController<UserProfile?>.broadcast();
    attempts.add(attempt);
    return attempt.stream;
  }

  Future<void> dispose() async {
    for (final attempt in attempts) {
      await attempt.close();
    }
  }
}

// Profile recovery deliberately renders an animating loading indicator.
// Advance route/provider frames without waiting for that animation to settle.
Future<void> _pumpProfileRoute(WidgetTester tester) async {
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
  await tester.pump();
}

/// The production router, signed in as a guest whose profile is ready,
/// opened at [location].
Future<GoRouter> _pumpSignedInAt(
  WidgetTester tester,
  String location, {
  List<Override> overrides = const [],
}) async {
  final profiles = _ControlledProfileRepository();
  final auth = onboarding_helpers.FakeAuthRepository()
    ..currentUserValue = onboarding_helpers.TestUser(
      uid: 'runner-1',
      phoneNumber: '+919876543210',
    );
  final container = onboarding_helpers.createOnboardingTestContainer(
    overrides: [
      app_router.initialAppLocationProvider.overrideWith((ref) => location),
      uidProvider.overrideWithValue(const AsyncData('runner-1')),
      authRepositoryProvider.overrideWithValue(auth),
      userProfileRepositoryProvider.overrideWithValue(profiles),
      onboardingDraftRepositoryProvider.overrideWithValue(
        onboarding_helpers.FakeOnboardingDraftRepository(),
      ),
      watchPaymentsForUserProvider(
        'runner-1',
      ).overrideWith((ref) => Stream.value(const [])),
      watchMyHostMembershipsProvider(
        'runner-1',
      ).overrideWith((ref) => Stream.value(const [])),
      ...overrides,
    ],
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await profiles.dispose();
    await auth.dispose();
  });
  final router = container.read(app_router.consumerGoRouterProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await _pumpProfileRoute(tester);
  profiles.attempts.single.add(buildSocialReadyUser());
  await _pumpProfileRoute(tester);
  return router;
}

void main() {
  testWidgets('a payment confirmation link without its receipt opens '
      'Payment history instead of crashing', (tester) async {
    final router = await _pumpSignedInAt(tester, '/payment-confirmation');

    expect(router.routeInformationProvider.value.uri.path, '/payment-history');
    expect(find.byType(PaymentHistoryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a payment return link opens its payment on a cold start', (
    tester,
  ) async {
    const paymentId = 'pp_0123456789abcdef0123456789abcdef';
    const link = '/app/booking/event-1?payment=$paymentId';
    final router = await _pumpSignedInAt(
      tester,
      link,
      overrides: [
        paymentReturnProvider(
          eventId: 'event-1',
          paymentId: paymentId,
        ).overrideWith((ref) => Completer<PaymentConfirmationData>().future),
      ],
    );

    expect(router.routeInformationProvider.value.uri.toString(), link);
    final screen = tester.widget<PaymentReturnScreen>(
      find.byType(PaymentReturnScreen),
    );
    expect(screen.eventId, 'event-1');
    expect(screen.paymentId, paymentId);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a team invite opens its event page with the team', (
    tester,
  ) async {
    final event = buildEvent();
    final router = await _pumpSignedInAt(
      tester,
      '/events/${event.id}/?team=team-1',
      overrides: [
        eventRepositoryProvider.overrideWithValue(
          FakeEventRepository()..fetchedEvent = event,
        ),
      ],
    );

    final uri = router.routeInformationProvider.value.uri;
    expect(uri.path, '/organizers/${event.organizerId}/events/${event.id}');
    expect(uri.queryParameters, {'team': 'team-1'});
    final screen = tester.widget<EventDetailScreen>(
      find.byType(EventDetailScreen),
    );
    expect(screen.invitedTo, 'team-1');
  });

  testWidgets('a team invite to an event that is gone says so', (tester) async {
    await _pumpSignedInAt(
      tester,
      '/events/gone/?team=team-1',
      overrides: [
        eventRepositoryProvider.overrideWithValue(FakeEventRepository()),
      ],
    );

    expect(find.byType(RouteNotFoundScreen), findsOneWidget);
  });

  // A prepaid membership renewal reminder links /app/memberships?m=<id>.
  testWidgets(
    'a renewal reminder link opens Your memberships on a cold start',
    (tester) async {
      final router = await _pumpSignedInAt(tester, '/app/memberships?m=hm_1');

      expect(router.routeInformationProvider.value.uri.path, '/memberships');
      expect(find.byType(MyMembershipsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a renewal reminder link opened signed out opens My '
      'memberships after sign-in', (tester) async {
    const link = '/app/memberships?m=hm_1';
    final profiles = _ControlledProfileRepository();
    final auth = onboarding_helpers.FakeAuthRepository();
    final container = onboarding_helpers.createOnboardingTestContainer(
      overrides: [
        app_router.initialAppLocationProvider.overrideWith((ref) => link),
        authRepositoryProvider.overrideWithValue(auth),
        userProfileRepositoryProvider.overrideWithValue(profiles),
        onboardingDraftRepositoryProvider.overrideWithValue(
          onboarding_helpers.FakeOnboardingDraftRepository(),
        ),
        watchMyHostMembershipsProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value(const [])),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await profiles.dispose();
      await auth.dispose();
    });
    final router = container.read(app_router.consumerGoRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    auth.emitAuthState(null);
    await _pumpProfileRoute(tester);

    final start = router.routeInformationProvider.value.uri;
    expect(start.path, '/start');
    expect(start.queryParameters['from'], link);
    expect(find.byType(AuthScreen), findsOneWidget);

    auth.emitAuthState(
      onboarding_helpers.TestUser(
        uid: 'runner-1',
        phoneNumber: '+919876543210',
      ),
    );
    await _pumpProfileRoute(tester);
    profiles.attempts.last.add(buildSocialReadyUser());
    await _pumpProfileRoute(tester);

    expect(router.routeInformationProvider.value.uri.path, '/memberships');
    expect(find.byType(MyMembershipsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // A page inside the tab bar's frame, pushed over one that covers the frame,
  // would stack a second frame with the same key.
  for (final page in [
    Routes.formProfilesScreen.path,
    Routes.formProfileReviewScreen.path.replaceFirst(':responseId', 'form-1'),
    Routes.profileEditScreen.path,
    Routes.youActivityScreen.path,
  ]) {
    testWidgets('$page opens over a page that covers the tabs', (tester) async {
      final router = await _pumpSignedInAt(
        tester,
        Routes.profileScreen.path,
        overrides: [
          fcmServiceProvider.overrideWithValue(UnsupportedTestFcmService()),
        ],
      );
      unawaited(router.push(Routes.settingsScreen.path));
      await _pumpProfileRoute(tester);
      unawaited(router.push(page));
      await _pumpProfileRoute(tester);
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, page);

      router.pop();
      await _pumpProfileRoute(tester);
      expect(router.state.uri.path, Routes.settingsScreen.path);
      router.pop();
      await _pumpProfileRoute(tester);
      expect(router.state.uri.path, Routes.profileScreen.path);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a notification about a city opens the Explore tab', (
    tester,
  ) async {
    final router = await _pumpSignedInAt(
      tester,
      Routes.profileScreen.path,
      overrides: [
        fcmServiceProvider.overrideWithValue(UnsupportedTestFcmService()),
      ],
    );
    unawaited(router.push(Routes.settingsScreen.path));
    await _pumpProfileRoute(tester);
    unawaited(
      openNotificationRoute(
        tester.element(find.byType(SettingsScreen)),
        Routes.exploreScreen.path,
      ),
    );
    await _pumpProfileRoute(tester);
    expect(tester.takeException(), isNull);
    expect(router.state.uri.path, Routes.exploreScreen.path);
  });

  testWidgets('only the tabs themselves stand inside their frame', (
    tester,
  ) async {
    final router = await _pumpSignedInAt(
      tester,
      Routes.profileScreen.path,
      overrides: [
        fcmServiceProvider.overrideWithValue(UnsupportedTestFcmService()),
      ],
    );
    final inside = <String?>[];
    void visit(List<RouteBase> routes) {
      for (final route in routes.cast<GoRoute>()) {
        if (route.parentNavigatorKey == null) inside.add(route.name);
        visit(route.routes);
      }
    }

    final tabs = router.configuration.routes
        .whereType<StatefulShellRoute>()
        .single;
    for (final branch in tabs.branches) {
      visit(branch.routes);
    }
    expect(inside, [
      Routes.dashboardScreen.name,
      Routes.exploreScreen.name,
      Routes.matchesListScreen.name,
      Routes.profileScreen.name,
    ]);
  });

  testWidgets('an unknown link shows the not-found page', (tester) async {
    final router = await _pumpSignedInAt(tester, '/no-such-page');

    final shown = router.routerDelegate.currentConfiguration;
    expect(shown.uri.path, '/no-such-page');
    expect(shown.isError, isTrue);
    expect(find.text('This page isn’t here'), findsOneWidget);
    expect(find.text('Go home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final profileExists in [true, false]) {
    testWidgets(
      'production router retries profile failure before '
      '${profileExists ? 'resuming the exact destination' : 'starting onboarding'}',
      (tester) async {
        const destination = '/payment-history?source=receipt&item=one%20two';
        final profiles = _ControlledProfileRepository();
        final auth = onboarding_helpers.FakeAuthRepository()
          ..currentUserValue = onboarding_helpers.TestUser(
            uid: 'runner-1',
            phoneNumber: '+919876543210',
          );
        final container = onboarding_helpers.createOnboardingTestContainer(
          overrides: [
            app_router.initialAppLocationProvider.overrideWith(
              (ref) => destination,
            ),
            uidProvider.overrideWithValue(const AsyncData('runner-1')),
            authRepositoryProvider.overrideWithValue(auth),
            userProfileRepositoryProvider.overrideWithValue(profiles),
            onboardingDraftRepositoryProvider.overrideWithValue(
              onboarding_helpers.FakeOnboardingDraftRepository(),
            ),
            watchPaymentsForUserProvider(
              'runner-1',
            ).overrideWith((ref) => Stream.value(const [])),
            watchMyHostMembershipsProvider(
              'runner-1',
            ).overrideWith((ref) => Stream.value(const [])),
          ],
        );
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          container.dispose();
          await profiles.dispose();
          await auth.dispose();
        });
        final router = container.read(app_router.consumerGoRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        );
        await _pumpProfileRoute(tester);
        expect(profiles.reads, ['runner-1']);
        profiles.attempts.single.addError(StateError('profile unavailable'));
        await _pumpProfileRoute(tester);

        expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(router.routeInformationProvider.value.uri.path, '/loading');
        expect(
          router.routeInformationProvider.value.uri.queryParameters['from'],
          destination,
        );

        await tester.tap(find.text('Try again'));
        await _pumpProfileRoute(tester);
        expect(profiles.reads, ['runner-1', 'runner-1']);
        expect(find.byType(CatchLocalizedErrorState), findsNothing);
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(router.routeInformationProvider.value.uri.path, '/loading');
        profiles.attempts.last.add(
          profileExists ? buildSocialReadyUser() : null,
        );
        await _pumpProfileRoute(tester);

        final uri = router.routeInformationProvider.value.uri;
        if (profileExists) {
          expect(uri.toString(), destination);
          expect(find.byType(PaymentHistoryScreen), findsOneWidget);
          expect(find.byType(OnboardingScreen), findsNothing);
        } else {
          expect(uri.path, '/onboarding');
          expect(uri.queryParameters['from'], destination);
          expect(find.byType(OnboardingScreen), findsOneWidget);
          expect(find.byType(PaymentHistoryScreen), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
