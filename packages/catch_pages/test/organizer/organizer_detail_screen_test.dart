import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/actions/organizer_follow_controller.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_pages/organizer/organizer_detail_screen.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_share_card.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:catch_test_support/dashboard_test_helpers.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

final _l10n = AppLocalizationsEn();

const _error = 'Something went wrong. Try again.';

OrganizerDetailViewModel _viewModel({
  Organizer? organizer,
  bool isHost = false,
  bool isMember = false,
  List<Event> events = const [],
  List<Review> reviews = const [],
  UserProfile? userProfile,
  String? uid = 'runner-1',
}) {
  final shown = organizer ?? buildOrganizer();
  final page = buildOrganizerPage(shown, events: events, reviews: reviews);
  return OrganizerDetailViewModel(
    page: page,
    organizer: shown,
    isHost: isHost,
    isMember: isMember,
    upcomingEvents: page.upcomingEvents,
    userProfile: userProfile ?? (uid == null ? null : buildUser(uid: uid)),
    uid: uid,
    isAuthenticated: uid != null,
  );
}

List<Override> _overrides({
  required String organizerId,
  required AsyncValue<OrganizerDetailViewModel?> viewModel,
  String? uid = 'runner-1',
  UserProfile? userProfile,
  Stream<UserProfile?>? profile,
  bool isMember = false,
  FakeOrganizersRepository? repository,
}) {
  return [
    uidProvider.overrideWith((ref) => Stream.value(uid)),
    watchUserProfileProvider.overrideWith(
      (ref) =>
          profile ??
          Stream.value(
            userProfile ?? (uid == null ? null : buildUser(uid: uid)),
          ),
    ),
    organizerDetailViewModelProvider(organizerId).overrideWithValue(viewModel),
    organizersRepositoryProvider.overrideWith(
      (ref) => repository ?? FakeOrganizersRepository(),
    ),
    watchPublishedHostMembershipPlansProvider(
      organizerId,
    ).overrideWith((ref) => Stream.value(const [])),
    if (uid != null) ...[
      watchOrganizerFollowProvider(organizerId, uid).overrideWith(
        (ref) => Stream.value(
          isMember ? membership(organizerId: organizerId, uid: uid) : null,
        ),
      ),
      watchMyHostMembershipsProvider(
        uid,
      ).overrideWith((ref) => Stream.value(const [])),
    ],
  ];
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required List<Override> overrides,
  String organizerId = 'club-1',
  Organizer? initialOrganizer,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: OrganizerDetailScreen(
          organizerId: organizerId,
          initialOrganizer: initialOrganizer,
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The screen behind a router with the routes it pushes, each a page that
/// names where it landed.
Future<void> _pumpRouted(
  WidgetTester tester, {
  required List<Override> overrides,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Center(
            child: CatchButton(
              label: 'Open organiser',
              onPressed: () => context.push('/organizers/club-1'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/organizers/:organizerId',
        builder: (_, state) => OrganizerDetailScreen(
          organizerId: state.pathParameters['organizerId']!,
        ),
      ),
      GoRoute(
        path: '/events/:organizerId/:eventId',
        name: Routes.eventDetailScreen.name,
        builder: (_, state) => Text('Event ${state.pathParameters['eventId']}'),
      ),
      GoRoute(
        path: Routes.onboardingScreen.path,
        builder: (_, state) => Text('Profile steps for ${state.uri}'),
      ),
      GoRoute(
        path: '/chat/:matchId',
        name: Routes.chatScreen.name,
        builder: (_, state) => Text('Chat ${state.pathParameters['matchId']}'),
      ),
      GoRoute(
        path: '/profiles/:uid',
        name: Routes.publicProfileScreen.name,
        builder: (_, state) => Text('Profile ${state.pathParameters['uid']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.text('Open organiser'));
  await pumpFeatureUi(tester);
}

void main() {
  for (final (size, variant) in [
    (const Size(390, 844), CatchTopBarVariant.subject),
    (const Size(1024, 1366), CatchTopBarVariant.tool),
  ]) {
    for (final loading in [true, false]) {
      testWidgets('the bar is ${variant.name} at ${size.width.toInt()}'
          '${loading ? ' while it loads' : ''}', (tester) async {
        await _pumpScreen(
          tester,
          size: size,
          overrides: _overrides(
            organizerId: 'club-1',
            viewModel: loading ? const AsyncLoading() : AsyncData(_viewModel()),
          ),
        );
        final bar = tester.widget<CatchTopBar>(find.byType(CatchTopBar));
        expect(bar.variant, variant);
      });
    }
  }

  testWidgets('a page that is not there is empty, not failed', (tester) async {
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        viewModel: const AsyncData(null),
      ),
    );
    expect(
      find.text(_l10n.organizersOrganizerDetailScreenTitleOrganizerNotFound),
      findsOneWidget,
    );
    expect(find.byType(CatchEmptyState), findsOneWidget);
    expect(find.byType(CatchErrorState), findsNothing);
    expect(find.byType(CatchErrorBackButton), findsOneWidget);
  });

  testWidgets('a guest opening the page is recorded once', (tester) async {
    final analytics = RecordingAnalyticsReporter();
    final overrides = [
      appAnalyticsProvider.overrideWithValue(analytics.guestAnalytics),
      ..._overrides(organizerId: 'club-1', viewModel: AsyncData(_viewModel())),
    ];
    await _pumpScreen(tester, overrides: overrides);
    await _pumpScreen(tester, overrides: overrides);
    expect(analytics.events, [
      const AnalyticsEventCall(AnalyticsEvents.organizerViewed, {
        AnalyticsParameters.organizerId: 'club-1',
      }),
    ]);
  });

  testWidgets('shows the initial organiser while live data loads', (
    tester,
  ) async {
    final organizer = buildOrganizer(name: 'Initial Club');
    await _pumpScreen(
      tester,
      initialOrganizer: organizer,
      overrides: _overrides(
        organizerId: organizer.id,
        viewModel: const AsyncLoading(),
      ),
    );

    expect(find.text('Initial Club'), findsWidgets);
    expect(find.byType(OrganizerColorHeader), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    Offset nameIn(Type top) => tester.getTopLeft(
      find.descendant(
        of: find.byType(top),
        matching: find.text('Initial Club'),
      ),
    );
    final top = nameIn(OrganizerColorHeader);

    // The page's own sections wait in grey, and the name stays where it is.
    expect(find.byType(OrganizerFollowSection), findsOneWidget);
    expect(find.bySemanticsLabel('Follow'), findsNothing);
    await _pumpScreen(
      tester,
      initialOrganizer: organizer,
      overrides: _overrides(
        organizerId: organizer.id,
        viewModel: AsyncData(_viewModel(organizer: organizer)),
      ),
    );
    expect(nameIn(OrganizerHeroImage), top);
  });

  testWidgets('an organizer opened from a link loads in the page shape', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        viewModel: const AsyncLoading(),
      ),
    );

    expect(find.byType(CatchLoadingIndicator), findsNothing);
    expect(tester.takeException(), isNull);
    expect(find.byType(OrganizerEventsSection), findsOneWidget);
    expect(find.byType(OrganizerNextUpSection), findsOneWidget);
    expect(
      tester
          .widgetList<CatchSkeleton>(find.byType(CatchSkeleton))
          .every((shape) => shape.enabled),
      isTrue,
    );
  });

  testWidgets('shows detail-provider errors', (tester) async {
    await _pumpScreen(
      tester,
      organizerId: 'club-err',
      overrides: _overrides(
        organizerId: 'club-err',
        uid: null,
        viewModel: AsyncError(StateError('detail failed'), StackTrace.empty),
      ),
    );

    expect(find.text(_error), findsOneWidget);
  });

  testWidgets('shows a not-found state', (tester) async {
    await _pumpScreen(
      tester,
      organizerId: 'club-missing',
      overrides: _overrides(
        organizerId: 'club-missing',
        uid: null,
        viewModel: const AsyncData(null),
      ),
    );

    expect(find.text('We can’t find this organizer'), findsOneWidget);
    expect(find.text('Their page may have been taken down.'), findsOneWidget);
  });

  for (final leaving in [false, true]) {
    testWidgets('shows ${leaving ? 'unfollow' : 'follow'} mutation errors', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: _overrides(
          organizerId: 'club-1',
          isMember: leaving,
          viewModel: AsyncData(_viewModel(isMember: leaving)),
        ),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            builder: catchNoticeOverlayBuilder,
            home: const OrganizerDetailScreen(organizerId: 'club-1'),
          ),
        ),
      );
      await tester.pump();

      final mutation = leaving
          ? OrganizerFollowController.leaveMutation
          : OrganizerFollowController.joinMutation;
      try {
        await mutation.run(container, (tx) async {
          throw StateError('follow failed');
        });
      } catch (_) {}
      await tester.pump();

      // Under the button, not over the page's name.
      expect(
        find.descendant(
          of: find.byType(OrganizerDetailBody),
          matching: find.text(_error),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text(_error)).dy,
        greaterThan(
          tester.getBottomLeft(find.byType(OrganizerFollowSection)).dy,
        ),
      );
      expect(
        tester
            .widgetList<CatchNotice>(find.byType(CatchNotice))
            .where((shown) => shown.notice.tone == CatchNoticeTone.danger),
        hasLength(1),
      );
      mutation.reset(container);
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      container.dispose();
      await pumpFeatureUi(tester);
    });
  }

  // The page says it, so the app does not also report it as a crash.
  testWidgets('a follow that fails leaves no error behind', (tester) async {
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        repository: FakeOrganizersRepository()
          ..joinError = StateError('follow failed'),
        viewModel: AsyncData(_viewModel()),
      ),
    );
    await tester.tap(find.byKey(OrganizerActionKeys.joinButton));
    await pumpFeatureUi(tester);
    expect(find.text(_error), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Follow and Following reach the repository', (tester) async {
    final repository = FakeOrganizersRepository();
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        repository: repository,
        viewModel: AsyncData(_viewModel()),
      ),
    );
    await tester.tap(find.byKey(OrganizerActionKeys.joinButton));
    await pumpFeatureUi(tester);
    expect(repository.joinedOrganizerId, 'club-1');

    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        repository: repository,
        isMember: true,
        viewModel: AsyncData(_viewModel(isMember: true)),
      ),
    );
    await tester.tap(find.byKey(OrganizerActionKeys.leaveButton));
    await pumpFeatureUi(tester);
    expect(repository.leftOrganizerId, 'club-1');
  });

  testWidgets('the top bar shows who it is, shares and goes back', (
    tester,
  ) async {
    final organizer = buildOrganizer(name: 'Rated Club');
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        viewModel: AsyncData(_viewModel(organizer: organizer)),
      ),
    );

    expect(find.text('Rated Club'), findsWidgets);
    expect(find.textContaining('Bandra'), findsOneWidget);

    await tester.tap(findByTooltip('Share'));
    await pumpFeatureUi(tester);
    expect(find.byType(OrganizerShareCard), findsOneWidget);
    await tester.tapAt(const Offset(195, 40));
    await pumpFeatureUi(tester);

    await tester.tap(findByTooltip('Back'));
    await pumpFeatureUi(tester);
    expect(find.text('Open organiser'), findsOneWidget);
  });

  testWidgets(
    'an organizer without a photo gets its format color, not initials',
    (tester) async {
      final organizer = buildOrganizer(name: 'Morning Miles');
      await _pumpScreen(
        tester,
        overrides: _overrides(
          organizerId: organizer.id,
          viewModel: AsyncData(_viewModel(organizer: organizer)),
        ),
      );

      expect(find.byType(OrganizerHeroImage), findsOneWidget);
      expect(find.byType(OrganizerPageCover), findsNothing);
      expect(find.text('MM'), findsNothing);
      expect(find.text('Morning Miles'), findsWidgets);
    },
  );

  testWidgets('the host sees the public page without follow or host tools', (
    tester,
  ) async {
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(
          uid: 'owner-1',
          displayName: 'Owner Host',
          role: OrganizerHostRole.owner,
        ),
        OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
      ],
    );
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        uid: 'owner-1',
        viewModel: AsyncData(
          _viewModel(organizer: organizer, isHost: true, uid: 'owner-1'),
        ),
      ),
    );

    expect(find.byKey(OrganizerActionKeys.joinButton), findsNothing);
    expect(find.byKey(OrganizerActionKeys.leaveButton), findsNothing);
    expect(findByTooltip('Share'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Co Host'), 300);
    for (final tool in [
      'Edit organizer',
      'Add event',
      'Payouts',
      'Host team',
      'Transfer ownership',
      'Remove host',
    ]) {
      expect(find.text(tool), findsNothing, reason: tool);
    }
    expect(findByTooltip('Add host'), findsNothing);
  });

  testWidgets('host rows name each role and message a host', (tester) async {
    final repository = FakeOrganizersRepository();
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(
          uid: 'owner-1',
          displayName: 'Owner Host',
          role: OrganizerHostRole.owner,
        ),
        OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
      ],
    );
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        repository: repository,
        userProfile: buildSocialReadyUser(),
        viewModel: AsyncData(
          _viewModel(organizer: organizer, userProfile: buildSocialReadyUser()),
        ),
      ),
    );

    final coHost = find.byKey(const ValueKey<String>('organizer-host-host-2'));
    await tester.scrollUntilVisible(coHost, 300);
    expect(find.text('Owner Host'), findsOneWidget);
    expect(find.text('Runs it'), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);
    await tester.tap(
      find.descendant(of: coHost, matching: find.text('Message')),
    );
    await pumpFeatureUi(tester);

    expect(repository.startedConversationOrganizerId, organizer.id);
    expect(repository.startedConversationHostUid, 'host-2');
    expect(find.textContaining('Chat '), findsOneWidget);
  });

  testWidgets('Message pressed before the profile is read waits for it', (
    tester,
  ) async {
    final repository = FakeOrganizersRepository();
    final profile = StreamController<UserProfile?>();
    addTearDown(profile.close);
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
      ],
    );
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        repository: repository,
        viewModel: AsyncData(_viewModel(organizer: organizer)),
        profile: profile.stream,
      ),
    );
    final message = find.text('Message');
    await tester.scrollUntilVisible(message, 300);
    await tester.tap(message);
    await pumpFeatureUi(tester);
    expect(repository.startedConversationHostUid, isNull);

    profile.add(buildSocialReadyUser());
    await pumpFeatureUi(tester);
    expect(repository.startedConversationHostUid, 'host-2');
    expect(find.textContaining('Chat '), findsOneWidget);
  });

  testWidgets('messaging a second host opens their chat, not the first one', (
    tester,
  ) async {
    final repository = FakeOrganizersRepository()
      ..conversations['host-1'] = Completer()
      ..conversations['host-2'] = Completer();
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(uid: 'host-1', displayName: 'One Host'),
        OrganizerHostProfile(uid: 'host-2', displayName: 'Two Host'),
      ],
    );
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        repository: repository,
        userProfile: buildSocialReadyUser(),
        viewModel: AsyncData(
          _viewModel(organizer: organizer, userProfile: buildSocialReadyUser()),
        ),
      ),
    );
    Finder message(String uid) => find.descendant(
      of: find.byKey(ValueKey<String>('organizer-host-$uid')),
      matching: find.text('Message'),
    );
    await tester.scrollUntilVisible(message('host-2'), 300);
    await tester.tap(message('host-1'));
    await tester.pump();
    await tester.tap(message('host-2'));
    await tester.pump();
    expect(repository.startedConversationHostUid, 'host-2');

    repository.conversations['host-1']!.complete('match-one');
    await pumpFeatureUi(tester);
    expect(find.textContaining('Chat '), findsNothing);
    repository.conversations['host-2']!.complete('match-two');
    await pumpFeatureUi(tester);
    expect(find.text('Chat match-two'), findsOneWidget);
  });

  testWidgets('notifications turned on and off again are both sent', (
    tester,
  ) async {
    final repository = FakeOrganizersRepository()
      ..firstNotificationChoice = Completer();
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: 'club-1',
        repository: repository,
        isMember: true,
        viewModel: AsyncData(_viewModel(isMember: true)),
      ),
    );
    final toggle = find.descendant(
      of: find.byType(OrganizerNotificationsRow),
      matching: find.byType(CatchSettingRow),
    );
    final before = tester.widget<CatchSettingRow>(toggle).value!;
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(repository.notificationChoices, [!before]);
    repository.firstNotificationChoice!.complete();
    await pumpFeatureUi(tester);
    expect(repository.notificationChoices, [!before, before]);
  });

  // The page says it, so the app does not also report it as a crash.
  testWidgets('a message that fails is said once and stays on the page', (
    tester,
  ) async {
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
      ],
    );
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        repository: FakeOrganizersRepository()
          ..conversationError = StateError('message failed'),
        userProfile: buildSocialReadyUser(),
        viewModel: AsyncData(
          _viewModel(organizer: organizer, userProfile: buildSocialReadyUser()),
        ),
      ),
    );
    final message = find.text('Message');
    await tester.scrollUntilVisible(message, 300);
    await tester.tap(message);
    await pumpFeatureUi(tester);

    expect(find.text(_error), findsOneWidget);
    expect(find.textContaining('Chat '), findsNothing);
    expect(tester.takeException(), isNull);
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
  });

  testWidgets('messaging a host with an unfinished profile opens it first', (
    tester,
  ) async {
    final repository = FakeOrganizersRepository();
    final organizer = buildOrganizer(
      hostProfiles: const [
        OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
      ],
    );
    final unfinished = buildUser(uid: 'runner-1');
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        repository: repository,
        userProfile: unfinished,
        viewModel: AsyncData(
          _viewModel(organizer: organizer, userProfile: unfinished),
        ),
      ),
    );

    final coHost = find.byKey(const ValueKey<String>('organizer-host-host-2'));
    await tester.scrollUntilVisible(coHost, 300);
    await tester.tap(
      find.descendant(of: coHost, matching: find.text('Message')),
    );
    await pumpFeatureUi(tester);

    expect(repository.startedConversationHostUid, isNull);
    final steps = profileCompletionLocation(
      from: '/organizers/${organizer.id}',
      reason: ProfileCompletionReason.message,
    );
    expect(
      find.text(
        'Profile steps for '
        '$steps',
      ),
      findsOneWidget,
    );
  });

  testWidgets('dates after the next one open the event', (tester) async {
    final organizer = buildOrganizer();
    await _pumpRouted(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        viewModel: AsyncData(
          _viewModel(
            organizer: organizer,
            events: [
              buildEvent(id: 'event-41', organizerId: organizer.id),
              buildEvent(id: 'event-42', organizerId: organizer.id),
            ],
          ),
        ),
      ),
    );

    final row = find.byKey(
      const ValueKey<String>('club-schedule-event-event-42'),
    );
    await tester.scrollUntilVisible(row, 300);
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(find.text('Event event-42'), findsOneWidget);
  });

  testWidgets('reviews are read-only on the page', (tester) async {
    final organizer = buildOrganizer(rating: 4.5, reviewCount: 2);
    await _pumpScreen(
      tester,
      overrides: _overrides(
        organizerId: organizer.id,
        viewModel: AsyncData(
          _viewModel(
            organizer: organizer,
            reviews: [
              buildReview(id: 'r1', comment: 'Most recent.'),
              buildReview(id: 'r2', comment: 'Second recent.'),
            ],
          ),
        ),
      ),
    );

    await tester.scrollUntilVisible(find.text('Most recent.'), 300);
    expect(find.text('Second recent.'), findsOneWidget);
    // The record names nobody's account, so no review reads as the guest's.
    expect(find.text('You'), findsNothing);
    expect(find.text('Write a review'), findsNothing);
    expect(find.text('Edit your review'), findsNothing);
  });

  // Long names on a narrow phone and at large text. The window is tall enough
  // to lay the whole page out, and any overflow fails.
  for (final (label, width, scale) in [
    ('320 wide', 320.0, 1.0),
    ('320 wide with larger text', 320.0, 1.3),
    ('390 wide with text doubled', 390.0, 2.0),
  ]) {
    for (final claim in [
      OrganizerPageClaim.verified,
      OrganizerPageClaim.unclaimed,
    ]) {
      testWidgets('a page that is ${claim.name} fits $label', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final organizer = buildOrganizer(
          name: 'Bandra Dawn and Dusk Running Collective',
          rating: 4.8,
          reviewCount: 42,
          memberCount: 21400,
          instagramHandle: '@bandradawnandduskcollective.example',
        );
        final page = buildOrganizerPage(
          organizer,
          claim: claim,
          verified: claim == OrganizerPageClaim.verified,
          category: 'Run club',
          headline: 'Low-pressure miles along the sea face, twice a week.',
          facts: const [
            OrganizerPageFact(
              label: 'Where we meet',
              value: 'Bandstand promenade, north entrance, Bandra West',
            ),
          ],
          events: [
            for (final day in [3, 6, 9])
              buildEvent(
                id: 'event-$day',
                startTime: DateTime.now().add(Duration(days: day)),
                priceInPaise: 129900,
              ),
          ],
          reviews: [
            buildReview(
              reviewerName: 'Neha Venkataraghavan',
              comment: 'Friendly hosts, clear routes, zero awkward hovering.',
            ),
          ],
        );
        await _pumpScreen(
          tester,
          size: Size(width, 6000),
          overrides: _overrides(
            organizerId: organizer.id,
            viewModel: AsyncData(
              OrganizerDetailViewModel(
                page: page,
                organizer: organizer,
                isHost: false,
                isMember: false,
                upcomingEvents: page.upcomingEvents,
                userProfile: buildUser(uid: 'runner-1'),
                uid: 'runner-1',
                isAuthenticated: true,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text(_l10n.organizerPageMoreDates), findsOneWidget);
        expect(find.text(_l10n.eventPageReviewsTitle), findsOneWidget);
      });
    }
  }
}
