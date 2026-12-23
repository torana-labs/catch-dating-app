import 'dart:async';
import 'dart:collection';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_bookings/data/event_check_in_location_service.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_connections/data/swipe_candidate_repository.dart';
import 'package:catch_connections/data/swipe_repository.dart';
import 'package:catch_connections/domain/match.dart';
import 'package:catch_discovery/actions/profile_location_initializer.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_messaging/data/activity_notification_repository.dart';
import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_organizers/data/organizer_draft_repository.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_pages/frame/app_router_root.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_payments/data/payment_history_repository.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/data/onboarding_draft_repository.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_test_support/app_shell/app_shell_test_fakes.dart';
import 'package:catch_test_support/empty_event_chat_repository.dart';
import 'package:catch_test_support/event_organizer_summary_fixture.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/onboarding_test_helpers.dart'
    as onboarding_helpers;
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

export 'package:catch_test_support/app_shell/app_shell_test_fakes.dart';

const testShellCity = CityData(
  name: 'mumbai',
  label: 'Mumbai',
  latitude: 19.076,
  longitude: 72.8777,
);

const _appShellTestFrame = Duration(milliseconds: 100);
const _mutationPresentationInterval = Duration(milliseconds: 350);

/// Pumps the installable app root with the router of the app under test:
/// Host journeys pass the Host entrypoint's `hostGoRouterProvider`, and the
/// guest suites pass the guest router through `pumpCatchAppShell`. The shared
/// harness names neither app, so it can sit below both of them.
Future<void> pumpAppShell(
  WidgetTester tester, {
  String initialRoute = '/',
  required List<Object> overrides,
  required ProviderListenable<GoRouter> routerProvider,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        initialAppLocationProvider.overrideWithValue(initialRoute),
        ...overrides.cast(),
      ],
      child: AppRouterRoot(routerProvider: routerProvider),
    ),
  );
  await pumpAppShellFrames(tester);
}

/// Route transitions in app-shell integration tests should use this named
/// helper instead of raw settle calls so transition timing stays centralized.
Future<void> pumpRoute(WidgetTester tester) => pumpAppShellFrames(tester);

Future<void> pumpAppShellFrames(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i += 1) {
    await tester.pump(_appShellTestFrame);
  }
}

/// Advances fake clocks and provider microtasks without draining the process
/// event queue, which can remain live for the lifetime of the mounted app.
Future<void> flushAppShellCallbacks(
  WidgetTester tester, {
  int frames = 4,
}) async {
  for (var i = 0; i < frames; i += 1) {
    await tester.pump(_appShellTestFrame);
  }
}

Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int frames = 40,
}) async {
  for (var i = 0; i < frames; i += 1) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(_appShellTestFrame);
  }
  throw TestFailure(
    'Expected $finder to appear within $frames app-shell frames.',
  );
}

Future<void> pumpMutationUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(_mutationPresentationInterval);
  await tester.pump();
}

Future<void> pumpSheet(WidgetTester tester) => pumpAppShellFrames(tester);

/// Opens a club the way a person does: taps its visible Explore card, row or
/// directory entry. Fails when none is on screen, so a journey proves the
/// club can be found.
Future<void> tapOrganizerCard(WidgetTester tester, Organizer organizer) async {
  final candidates = [
    for (final prefix in ['explore-organizer', 'explore-club-row'])
      find.byKey(ValueKey<String>('$prefix-${organizer.id}')).hitTestable(),
    find
        .byKey(ValueKey<String>('club-directory-${organizer.id}'))
        .hitTestable(),
  ];
  for (var frame = 0; frame < 40; frame += 1) {
    for (final visible in candidates) {
      if (visible.evaluate().isEmpty) continue;
      expect(
        visible,
        findsOneWidget,
        reason: 'Exactly one visible entry of this kind must open the club.',
      );
      await tester.tap(visible);
      await pumpRoute(tester);
      expect(
        visible,
        findsNothing,
        reason: 'Tapping the club entry must open the club.',
      );
      return;
    }
    await tester.pump(_appShellTestFrame);
  }
  throw TestFailure('No visible card, row or directory entry opens the club.');
}

/// Opens an event the way a person does: taps it on the open club's page,
/// where the next one is the spotlight and later ones are rows. Fails when it
/// is missing or does not navigate.
Future<void> tapScheduleEvent(WidgetTester tester, Event event) async {
  final card = find.byKey(ValueKey<String>('club-schedule-event-${event.id}'));
  // The schedule is a lazy list below the club summary, so scroll to it.
  final page = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  await pumpUntilFound(tester, page);
  await tester.scrollUntilVisible(card, 300, scrollable: page.first);
  await pumpAppShellFrames(tester);
  expect(
    card.hitTestable(),
    findsOneWidget,
    reason: 'The club schedule must show ${event.id}.',
  );
  await tester.tap(card.hitTestable());
  await pumpRoute(tester);
  expect(
    card.hitTestable(),
    findsNothing,
    reason: 'Tapping the schedule card must open the event.',
  );
}

/// Opens the sheet that holds a guest's own booking: cancelling, leaving the
/// waitlist, messages and privacy.
Future<void> openManageBooking(WidgetTester tester) async {
  await pumpUntilFound(tester, find.text('Manage booking'));
  await tester.ensureVisible(find.text('Manage booking'));
  await pumpAppShellFrames(tester);
  await tester.tap(find.text('Manage booking'));
  await pumpRoute(tester);
}

/// Setup only: pushes the club route without the screen that links to it.
/// A journey that names its navigation uses [tapOrganizerCard].
Future<void> openOrganizerDetailDirect(
  WidgetTester tester,
  Organizer organizer,
) async {
  final router = _routerFor(tester);
  unawaited(
    router.pushNamed(
      Routes.organizerDetailScreen.name,
      pathParameters: {'organizerId': organizer.id},
      extra: organizer,
    ),
  );
  await pumpRoute(tester);
}

/// Setup only: pushes the event route without the screen that links to it.
/// A journey that names its navigation uses [tapScheduleEvent].
Future<void> openEventDetailDirect(
  WidgetTester tester, {
  required Organizer organizer,
  required Event event,
  bool settle = true,
}) async {
  final router = _routerFor(tester);
  unawaited(
    router.pushNamed(
      Routes.eventDetailScreen.name,
      pathParameters: {'organizerId': organizer.id, 'eventId': event.id},
      extra: event,
    ),
  );
  if (settle) {
    await pumpRoute(tester);
  } else {
    await pumpMutationUi(tester);
  }
}

/// Pushes the retired swipe deck's route, which now redirects to the
/// event's after-event screen.
Future<void> openRetiredSwipeDeckRoute(WidgetTester tester, Event event) async {
  final router = _routerFor(tester);
  unawaited(
    router.pushNamed(
      Routes.swipeEventScreen.name,
      pathParameters: {'eventId': event.id},
    ),
  );
  await pumpRoute(tester);
}

GoRouter _routerFor(WidgetTester tester) {
  // App-shell child routes are presented on the root navigator, so the shell
  // itself is absent while one is visible. The root navigator inherits the
  // same GoRouter whether or not the shell is showing, so it is the stable
  // routing context in both states and in either app.
  final navigator = find.byType(Navigator);
  expect(navigator, findsWidgets);
  return GoRouter.of(tester.element(navigator.first));
}

Future<void> openAppTab(WidgetTester tester, String label) async {
  final destination = find.descendant(
    of: find.byKey(AppShellKeys.navigationBar),
    matching: find.bySemanticsLabel(label),
  );
  expect(
    destination,
    findsOneWidget,
    reason: 'The app-shell navigation must expose $label.',
  );
  await tester.tap(destination);
  await pumpRoute(tester);
}

/// Canonical fake app backend for app-shell integration tests.
///
/// New providers required to boot [AppRouterRoot] should get a deterministic fake or
/// no-op default here so provider additions fail in this support file instead
/// of in every feature-flow test.
AppShellTestOverrides appShellTestOverrides({
  required String? uid,
  required UserProfile? user,
  List<Organizer> organizers = const [],
  Set<String> joinedOrganizerIds = const {},
  List<Event> signedUpEvents = const [],
  List<Event> attendedEvents = const [],
  List<Event> recommendedEvents = const [],
  Map<String, List<Event>> organizerEvents = const {},
  Map<String, List<EventParticipation>> eventParticipations = const {},
  List<EventViewerState> eventViewerStates = const [],
  Map<String, List<Review>> organizerReviews = const {},
  Map<String, List<Review>> eventReviews = const {},
  List<Review> reviewsByUser = const [],
  List<PublicProfile> swipeCandidates = const [],
  List<Match> matches = const [],
  List<PublicProfile> publicProfiles = const [],
  ConversationRepository? conversationRepository,
  PaymentRepository? paymentRepository,
  EventRepository? eventRepository,
  OrganizersRepository? organizersRepository,
  AuthRepository? authRepository,
  SafetyRepository? safetyRepository,
  UserProfileRepository? userProfileRepository,
  ReviewsRepository? reviewsRepository,
  SwipeRepository? swipeRepository,
  ImageUploadRepository? imageUploadRepository,
  AppAnalytics? analytics,
  ErrorLogger? errorLogger,
  FcmService? fcmService,
  bool initializeFcm = false,
}) {
  final knownEventsById = <String, Event>{
    for (final event in signedUpEvents) event.id: event,
    for (final event in attendedEvents) event.id: event,
    for (final event in recommendedEvents) event.id: event,
    for (final event in organizerEvents.values.expand((events) => events))
      event.id: event,
  };
  final organizersById = {
    for (final organizer in organizers) organizer.id: organizer,
  };
  final knownOrganizerIds = knownEventsById.values
      .map((event) => event.organizerId)
      .toSet();
  final resolvedOrganizersRepository =
      organizersRepository ??
      (organizer_helpers.FakeOrganizersRepository()
        ..organizersById.addAll(organizersById)
        ..organizersByLocation[testShellCity.name] = organizers);
  final participationsByEventId = <String, EventParticipation>{
    if (uid != null)
      for (final event in signedUpEvents)
        event.id: event_helpers.buildEventParticipation(event: event, uid: uid),
    if (uid != null)
      for (final event in attendedEvents)
        event.id: event_helpers.buildEventParticipation(
          event: event,
          uid: uid,
          status: EventParticipationStatus.attended,
        ),
  };
  final participationsForEvent = <String, List<EventParticipation>>{
    for (final entry in eventParticipations.entries)
      entry.key: entry.value.toList(),
  };
  for (final entry in participationsByEventId.entries) {
    final list = participationsForEvent.putIfAbsent(
      entry.key,
      () => <EventParticipation>[],
    );
    if (!list.any((participation) => participation.uid == entry.value.uid)) {
      list.add(entry.value);
    }
  }
  final participationRepository =
      event_helpers.FakeEventParticipationRepository()
        ..eventParticipations.addAll(participationsForEvent)
        ..userParticipations.addAll({
          ?uid: participationsByEventId.values.toList(),
        });

  return AppShellTestOverrides._(
    organizers: organizers,
    joinedOrganizerIds: joinedOrganizerIds,
    [
      // Canonical observations are explicit test inputs, independent of local
      // membership, participation and capacity fixtures. Missing reads fail closed.
      if (uid != null)
        for (final viewer in eventViewerStates)
          eventViewerStateProvider(
            viewer.eventId,
            uid,
          ).overrideWithValue(AsyncData(viewer)),
      forceUpdateRequiredProvider.overrideWithValue(const AsyncData(false)),
      forceUpdateRefreshProvider.overrideWithValue(
        ({required invalidatePackageInfo, shouldInvalidate}) async {},
      ),
      profileLocationInitializerProvider.overrideWith(
        _NoopProfileLocationInitializer.new,
      ),
      appAnalyticsProvider.overrideWithValue(
        analytics ??
            AppAnalytics(
              reporter: const NoopAnalyticsReporter(),
              shouldCollect: false,
            ),
      ),
      errorLoggerProvider.overrideWithValue(
        errorLogger ?? ErrorLogger.silent(),
      ),
      appConnectivityProvider.overrideWith(
        (ref) => Stream.value(const [ConnectivityResult.wifi]),
      ),
      deviceLocationProvider.overrideWith(_NoDeviceLocation.new),
      cityListProvider.overrideWith((ref) async => const [testShellCity]),
      onboardingDraftRepositoryProvider.overrideWithValue(
        onboarding_helpers.FakeOnboardingDraftRepository(),
      ),
      authRepositoryProvider.overrideWithValue(
        authRepository ??
            FakeShellAuthRepository(uid: uid, phoneNumber: user?.phoneNumber),
      ),
      userProfileRepositoryProvider.overrideWithValue(
        userProfileRepository ?? FakeShellUserProfileRepository(user: user),
      ),
      uidProvider.overrideWith((ref) => Stream.value(uid)),
      watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
      // Organizer pages show signed-in guests the organizer's membership plans.
      watchPublishedHostMembershipPlansProvider.overrideWith(
        (ref, _) => Stream.value(const []),
      ),
      watchMyHostMembershipsProvider.overrideWith(
        (ref, _) => Stream.value(const []),
      ),
      watchOrganizersByLocationProvider(
        testShellCity.name,
      ).overrideWith((ref) => Stream.value(organizers)),
      reviewsRepositoryProvider.overrideWithValue(
        reviewsRepository ??
            FakeShellReviewsRepository(
              organizerReviews: organizerReviews,
              eventReviews: eventReviews,
              reviewsByUser: reviewsByUser,
            ),
      ),
      organizersRepositoryProvider.overrideWithValue(
        resolvedOrganizersRepository,
      ),
      organizerDraftRepositoryProvider.overrideWithValue(
        FakeShellOrganizerDraftRepository(),
      ),
      swipeCandidateRepositoryProvider.overrideWithValue(
        FakeShellSwipeCandidateRepository(candidates: swipeCandidates),
      ),
      swipeRepositoryProvider.overrideWithValue(
        swipeRepository ?? FakeShellSwipeRepository(),
      ),
      safetyRepositoryProvider.overrideWithValue(
        safetyRepository ?? FakeShellSafetyRepository(),
      ),
      publicProfileRepositoryProvider.overrideWithValue(
        FakeShellPublicProfileRepository(publicProfiles),
      ),
      eventDiscoveryRepositoryProvider.overrideWithValue(
        // Discovery returns events as the triggers leave them: each carries
        // its organizer's summary, which Explore reads instead of the organizer.
        FakeShellEventDiscoveryRepository([
          for (final event in knownEventsById.values)
            if (organizersById[event.organizerId] case final organizer?)
              ...eventsCarrying(organizer, [event])
            else
              event,
        ]),
      ),
      eventSuccessRepositoryProvider.overrideWithValue(
        EventSuccessRepository(FakeFirebaseFirestore()),
      ),
      eventTicketCodeProvider.overrideWith(
        (ref, eventId) =>
            EventTicketQrPayload(eventId: eventId, ticketCode: 'TK-0001-AA'),
      ),
      if (imageUploadRepository != null)
        imageUploadRepositoryProvider.overrideWithValue(imageUploadRepository),
      fcmServiceProvider.overrideWithValue(
        initializeFcm && fcmService != null
            ? fcmService
            : UnsupportedTestFcmService(),
      ),
      for (final organizer in organizers) ...[
        watchOrganizerProvider(
          organizer.id,
        ).overrideWith((ref) => Stream.value(organizer)),
        watchEventsForOrganizerProvider(organizer.id).overrideWithValue(
          AsyncData<List<Event>>(organizerEvents[organizer.id] ?? const []),
        ),
        watchOrganizerPageProvider(organizer.id).overrideWith(
          (ref) => Stream.value(
            buildOrganizerPage(
              organizer,
              events: organizerEvents[organizer.id] ?? const [],
              reviews: organizerReviews[organizer.id] ?? const [],
            ),
          ),
        ),
        watchReviewsForOrganizerProvider(organizer.id).overrideWithValue(
          AsyncData<List<Review>>(organizerReviews[organizer.id] ?? const []),
        ),
        if (uid != null)
          watchOrganizerFollowProvider(organizer.id, uid).overrideWith(
            (ref) => Stream.value(
              joinedOrganizerIds.contains(organizer.id)
                  ? OrganizerFollow(
                      id: organizerFollowId(
                        organizerId: organizer.id,
                        uid: uid,
                      ),
                      organizerId: organizer.id,
                      uid: uid,
                      status: OrganizerFollowStatus.active,
                      followedAt: DateTime(2026),
                    )
                  : null,
            ),
          ),
      ],
      for (final organizerId in knownOrganizerIds)
        fetchOrganizerProvider(
          organizerId,
        ).overrideWith((ref) async => _organizerById(organizers, organizerId)),
      for (final event in knownEventsById.values) ...[
        watchEventProvider(event.id).overrideWith((ref) => Stream.value(event)),
        watchEventPageProvider(event.id).overrideWith(
          (ref) => Stream.value(
            buildEventPage(
              event,
              organizer: organizersById[event.organizerId],
              reviews: eventReviews[event.id] ?? const [],
            ),
          ),
        ),
        watchReviewsForEventProvider(event.id).overrideWithValue(
          AsyncData<List<Review>>(eventReviews[event.id] ?? const []),
        ),
        watchEventParticipationsForEventProvider(event.id).overrideWithValue(
          AsyncData<List<EventParticipation>>(
            eventParticipations[event.id] ?? const [],
          ),
        ),
        if (uid != null) ...[
          watchSavedEventProvider(
            uid,
            event.id,
          ).overrideWithValue(const AsyncData(null)),
          watchEventParticipationProvider(
            event.id,
            uid,
          ).overrideWithValue(AsyncData(participationsByEventId[event.id])),
        ],
      ],
      eventRepositoryProvider.overrideWithValue(
        eventRepository ?? event_helpers.FakeEventRepository(),
      ),
      eventParticipationRepositoryProvider.overrideWithValue(
        participationRepository,
      ),
      eventDraftRepositoryProvider.overrideWithValue(
        FakeShellEventDraftRepository(),
      ),
      paymentRepositoryProvider.overrideWithValue(
        paymentRepository ?? event_helpers.FakePaymentRepository(),
      ),
      celebrationEffectsControllerProvider.overrideWithValue(
        _NoopCelebrationEffectsController(),
      ),
      eventCheckInLocationServiceProvider.overrideWithValue(
        const _FakeEventCheckInLocationService(),
      ),
      if (uid != null) ...[
        watchSignedUpEventCardsProvider(
          uid,
        ).overrideWithValue(AsyncData(guestEventCardsOf(signedUpEvents))),
        watchAttendedEventCardsProvider(
          uid,
        ).overrideWithValue(AsyncData(guestEventCardsOf(attendedEvents))),
        watchActivityNotificationsProvider(
          uid,
        ).overrideWithValue(const AsyncData([])),
        watchEventParticipationsForUserProvider(uid).overrideWith(
          (ref) => Stream.value(participationsByEventId.values.toList()),
        ),
        watchSavedEventsForUserProvider(
          uid,
        ).overrideWith((ref) => Stream.value(const [])),
        watchPaymentsForUserProvider(
          uid,
        ).overrideWith((ref) => Stream.value(const [])),
        watchReviewsByUserProvider(
          uid,
        ).overrideWith((ref) => Stream.value(reviewsByUser)),
        watchActiveOrganizerFollowsForUserProvider(uid).overrideWith(
          (ref) => Stream.value([
            for (final organizerId in joinedOrganizerIds)
              OrganizerFollow(
                id: organizerFollowId(organizerId: organizerId, uid: uid),
                organizerId: organizerId,
                uid: uid,
                status: OrganizerFollowStatus.active,
                followedAt: DateTime(2026),
              ),
          ]),
        ),
        watchOrganizersHostedByProvider(uid).overrideWithValue(
          AsyncData<List<Organizer>>(
            organizers
                .where((organizer) => organizer.hostUserId == uid)
                .toList(growable: false),
          ),
        ),
        watchMatchesForUserProvider(
          uid,
        ).overrideWith((ref) => Stream.value(matches)),
        totalUnreadCountProvider(uid).overrideWithValue(0),
        eventChatRepositoryProvider.overrideWithValue(
          EmptyEventChatRepository(),
        ),
        conversationRepositoryProvider.overrideWithValue(
          conversationRepository ?? FakeShellConversationRepository(),
        ),
        for (final match in matches) ...[
          matchStreamProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(match)),
          watchConversationMessagesProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(const <ChatMessage>[])),
        ],
        for (final profile in publicProfiles)
          watchPublicProfileProvider(
            profile.uid,
          ).overrideWith((ref) => Stream.value(profile)),
        if (matches.isEmpty)
          chatsListViewModelProvider.overrideWithValue(
            const AsyncData(
              ChatsListViewModel(
                newMatches: [],
                conversations: [],
                totalThreadCount: 0,
              ),
            ),
          ),
      ],
    ],
  );
}

/// The overrides [appShellTestOverrides] builds, with the organizers it was
/// given.
///
/// The harness names neither app, so it can't override a screen's own
/// providers. An app's entry point, such as the guest app's
/// `pumpCatchAppShell`, reads the organizers here to fake its screens.
final class AppShellTestOverrides extends ListBase<Object> {
  AppShellTestOverrides._(
    this._overrides, {
    required this.organizers,
    required this.joinedOrganizerIds,
  });

  final List<Object> _overrides;

  /// Every organizer the fake backend knows.
  final List<Organizer> organizers;

  /// The organizers the signed-in person has joined.
  final Set<String> joinedOrganizerIds;

  @override
  int get length => _overrides.length;

  @override
  set length(int newLength) => _overrides.length = newLength;

  @override
  Object operator [](int index) => _overrides[index];

  @override
  void operator []=(int index, Object value) => _overrides[index] = value;

  @override
  void add(Object element) => _overrides.add(element);

  @override
  void addAll(Iterable<Object> iterable) => _overrides.addAll(iterable);
}

Organizer? _organizerById(List<Organizer> organizers, String id) {
  for (final organizer in organizers) {
    if (organizer.id == id) return organizer;
  }
  return null;
}

class _NoopProfileLocationInitializer extends ProfileLocationInitializer {
  @override
  Future<void> build() async {}
}

class _NoDeviceLocation extends DeviceLocation {
  @override
  Future<LocationCoordinate?> build() async => null;
}

class _FakeEventCheckInLocationService implements EventCheckInLocationService {
  const _FakeEventCheckInLocationService();

  @override
  Future<EventCheckInLocation> getCurrentLocation() async {
    return const EventCheckInLocation(latitude: 19.07, longitude: 72.87);
  }
}

class _NoopCelebrationEffectsController extends CelebrationEffectsController {
  _NoopCelebrationEffectsController();

  @override
  Future<void> play(CelebrationMomentKind kind) async {}
}
