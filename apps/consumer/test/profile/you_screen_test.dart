import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_consumer_app/profile/activity/you_activity_screen.dart';
import 'package:catch_consumer_app/profile/profile_edit_screen.dart';
import 'package:catch_consumer_app/profile/profile_screen.dart';
import 'package:catch_consumer_app/profile/you_body.dart';
import 'package:catch_consumer_app/profile/you_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_insights/data/user_analytics_repository.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/payment.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_insights.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  final user = buildUser(
    name: 'Asha Rao',
    gender: Gender.woman,
    bio: 'Quiz team captain and slow runner.',
  ).copyWith(city: 'in-mp-indore', instagramHandle: '@asha.runs');
  final event = buildEvent();

  Payment payment(String id, int amount, DateTime at, PaymentStatus status) =>
      Payment(
        id: id,
        userId: user.uid,
        orderId: 'order-$id',
        paymentId: 'pay-$id',
        eventId: event.id,
        amount: amount,
        status: status,
        createdAt: at,
      );

  Future<GoRouter> pumpYou(
    WidgetTester tester, {
    Stream<UserProfile?>? profile,
    List<Event> plans = const [],
    List<Event> saved = const [],
    List<Payment> payments = const [],
    List<HostMembership> memberships = const [],
    Future<bool> Function()? launch,
    bool settle = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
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
          path: Routes.profileEditScreen.path,
          name: Routes.profileEditScreen.name,
          builder: (context, state) => const ProfileEditScreen(),
        ),
        GoRoute(
          path: Routes.youActivityScreen.path,
          name: Routes.youActivityScreen.name,
          builder: (context, state) => const YouActivityScreen(),
        ),
        GoRoute(
          path: Routes.onboardingScreen.path,
          builder: (context, state) => Scaffold(
            body: Text('intent: ${state.uri.queryParameters['intent']}'),
          ),
        ),
        for (final route in [
          Routes.calendarScreen,
          Routes.savedEventsScreen,
          Routes.formProfilesScreen,
          Routes.myMembershipsScreen,
          Routes.reviewsHistoryScreen,
          Routes.paymentHistoryScreen,
          Routes.settingsScreen,
        ])
          GoRoute(
            path: route.path == Routes.formProfilesScreen.path
                ? '/forms-test'
                : route.path,
            name: route.name,
            builder: (context, state) =>
                Scaffold(body: Text('${route.name} reached')),
          ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchUserProfileProvider.overrideWith(
            (ref) => profile ?? Stream.value(user),
          ),
          watchSignedUpEventCardsProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(guestEventCardsOf(plans))),
          watchSavedEventCardsProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(guestEventCardsOf(saved))),
          watchAttendedEventCardsProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(const [])),
          watchPaymentsForUserProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(payments)),
          watchMyHostMembershipsProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(memberships)),
          if (launch != null) ...[
            liveBrandProvider.overrideWith((ref) async => LiveBrand.generated),
            externalUrlLauncherProvider.overrideWithValue(
              (_, {mode = LaunchMode.platformDefault}) => launch(),
            ),
          ],
          userAnalyticsRepositoryProvider.overrideWithValue(
            ProfileFixtureUserAnalyticsRepository(
              report: ProfileSurfaceFixtures.analyticsReport,
            ),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    if (settle) {
      await pumpFeatureUi(tester);
    } else {
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    }
    return router;
  }

  testWidgets('shows who the guest is and who sees what', (tester) async {
    await pumpYou(tester);

    expect(find.text('You'), findsOneWidget);
    expect(find.text('Asha Rao'), findsOneWidget);
    // The stored market id reads as the city's name.
    expect(find.textContaining('Woman · Indore'), findsOneWidget);
    expect(find.textContaining('in-mp-indore'), findsNothing);
    expect(find.text('Quiz team captain and slow runner.'), findsOneWidget);
    expect(find.textContaining('@asha.runs on Instagram. Your age'), findsOne);
    expect(find.byKey(const ValueKey('you-host-spotlight')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each row says what is there', (tester) async {
    DateTime inDays(int days) => DateTime.now().add(Duration(days: days));
    await pumpYou(
      tester,
      // A plan that is over and one that was called off are not coming up.
      plans: [
        buildEvent(id: 'next', startTime: inDays(2)),
        buildEvent(id: 'later', startTime: inDays(9)),
        buildEvent(id: 'over', startTime: inDays(-3)),
        buildEvent(
          id: 'off',
          startTime: inDays(4),
          status: EventLifecycleStatus.cancelled,
        ),
      ],
      saved: [
        buildEvent(id: 'saved', startTime: inDays(5)),
        buildEvent(id: 'missed', startTime: inDays(-5)),
      ],
      payments: [
        payment('a', 99800, DateTime(2026, 10, 27), PaymentStatus.completed),
        payment('b', 50000, DateTime(2026, 10, 3), PaymentStatus.completed),
        payment('c', 10000, DateTime(2026, 11, 2), PaymentStatus.failed),
      ],
    );

    // Saved events have no row of their own: Your plans lists them.
    expect(find.text('2 coming up · 1 saved'), findsOneWidget);
    expect(find.byKey(const ValueKey('you-row-saved')), findsNothing);
    expect(find.text('Last paid ₹998 on 27 Oct'), findsOneWidget);
  });

  testWidgets('says plainly when nothing is there yet', (tester) async {
    await pumpYou(tester);

    expect(find.text('Nothing booked yet'), findsOneWidget);
    expect(find.text('No payments yet'), findsOneWidget);
  });

  for (final (destination, route) in [
    (YouDestination.plans, Routes.calendarScreen),
    (YouDestination.forms, Routes.formProfilesScreen),
    (YouDestination.memberships, Routes.myMembershipsScreen),
    (YouDestination.reviews, Routes.reviewsHistoryScreen),
    (YouDestination.payments, Routes.paymentHistoryScreen),
  ]) {
    testWidgets('the ${destination.name} row opens ${route.name}', (
      tester,
    ) async {
      await pumpYou(tester);
      final row = find.byKey(ValueKey('you-row-${destination.name}'));
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await pumpFeatureUi(tester);

      expect(find.text('${route.name} reached'), findsOneWidget);
    });
  }

  testWidgets('the memberships row counts the current ones', (tester) async {
    await pumpYou(
      tester,
      memberships: [
        testMembership(),
        testMembership(id: 'ended', status: 'expired'),
      ],
    );

    final row = find.byKey(const ValueKey('you-row-memberships'));
    expect(
      find.descendant(of: row, matching: find.text('1 active')),
      findsOneWidget,
    );
  });

  testWidgets('settings opens from the top bar only', (tester) async {
    await pumpYou(tester);
    expect(find.byKey(const ValueKey('you-row-settings')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('you-settings')));
    await pumpFeatureUi(tester);

    expect(find.text('${Routes.settingsScreen.name} reached'), findsOneWidget);
  });

  testWidgets('the activity row pushes Your activity', (tester) async {
    await pumpYou(tester);
    final row = find.byKey(const ValueKey('you-row-activity'));
    expect(
      find.descendant(of: row, matching: find.text('Your activity')),
      findsOneWidget,
    );
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await pumpFeatureUi(tester);

    expect(find.byType(YouActivityScreen), findsOneWidget);
  });

  testWidgets('Edit pushes profile editing', (tester) async {
    await pumpYou(tester);
    await tester.tap(find.byKey(const ValueKey('you-edit')));
    await pumpFeatureUi(tester);

    expect(find.byType(ProfileEditScreen), findsOneWidget);
    expect(find.text('Your profile'), findsOneWidget);
  });

  testWidgets('shows how strong the profile is and what to add next', (
    tester,
  ) async {
    await pumpYou(tester);

    final strength = find.byKey(const ValueKey('you-profile-strength'));
    expect(strength, findsOneWidget);
    expect(
      find.descendant(of: strength, matching: find.text('Profile strength')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: strength, matching: find.byType(CatchMeter)),
      findsOneWidget,
    );
    expect(find.textContaining('of 5 done'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('looking for'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a strength suggestion opens profile editing', (tester) async {
    await pumpYou(tester);
    final row = find.byKey(const ValueKey('you-strength-photos'));
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await pumpFeatureUi(tester);

    expect(find.byType(ProfileEditScreen), findsOneWidget);
  });

  testWidgets('a Host app that did not open is said over its row', (
    tester,
  ) async {
    var opens = false;
    await pumpYou(tester, launch: () async => opens);
    final row = find.byKey(const ValueKey<String>('you-host-spotlight'));
    final said = find.text('Couldn’t open the host app. Try again.');
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(said, findsOneWidget);
    expect(tester.getBottomLeft(said).dy, lessThan(tester.getTopLeft(row).dy));

    opens = true;
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(said, findsNothing);
  });

  testWidgets('hides the strength tile once everything is done', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: YouBody(
            state: YouState(
              status: YouStatus.content,
              user: user,
              quality: const ProfileQualitySummary(
                score: 100,
                completedItems: 5,
                totalItems: 5,
                suggestions: [],
              ),
            ),
            onOpen: (_) {},
            onRetry: () {},
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.byType(YouStrengthSection), findsNothing);
  });

  testWidgets('shows the skeleton while the profile loads', (tester) async {
    await pumpYou(
      tester,
      profile: const Stream<UserProfile?>.empty(),
      settle: false,
    );

    expect(find.byKey(const ValueKey('you-row-plans')), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.textContaining('Nothing booked').hitTestable(), findsNothing);
  });

  testWidgets('keeps the rows when the profile is not finished', (
    tester,
  ) async {
    await pumpYou(tester, profile: Stream<UserProfile?>.value(null));

    expect(find.text('Finish your profile'), findsOneWidget);
    expect(find.byKey(const ValueKey('you-row-payments')), findsOneWidget);
    expect(find.byKey(const ValueKey('you-settings')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('finish-profile')));
    await pumpFeatureUi(tester);
    expect(find.text('intent: complete-profile'), findsOneWidget);
  });

  test('the last payment is the newest one that went through', () {
    final newest = payment(
      'a',
      100,
      DateTime(2026, 10, 27),
      PaymentStatus.completed,
    );
    expect(
      youLastPayment([
        payment('b', 100, DateTime(2026, 10, 3), PaymentStatus.completed),
        newest,
        payment('c', 100, DateTime(2026, 11, 3), PaymentStatus.refunded),
      ]),
      newest,
    );
    expect(youLastPayment(const []), isNull);
  });

  testWidgets('a refunded payment is not "No payments yet"', (tester) async {
    await pumpYou(
      tester,
      payments: [
        payment('a', 99800, DateTime(2026, 10, 27), PaymentStatus.refunded),
      ],
    );
    expect(find.text('No payments yet'), findsNothing);
    expect(find.textContaining('Last paid'), findsNothing);
  });
}
