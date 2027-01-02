import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/data/health_activity_repository.dart';
import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_discovery/data/explore_recommendations_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/dashboard_test_helpers.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('dashboardHomeScreenStateProvider', () {
    test(
      'returns the signed-out empty state without notification chrome',
      () async {
        final container = ProviderContainer(
          overrides: [
            watchUserProfileProvider.overrideWithValue(
              const AsyncData<UserProfile?>(null),
            ),
          ],
        );
        addTearDown(container.dispose);

        final state = container.read(dashboardHomeScreenStateProvider);
        expect(state.status, DashboardHomeScreenStatus.empty);
        expect(state.notificationUid, isNull);
        expect(state.header.title(_l10n, DateTime(2026, 6, 1, 9)), 'Morning');
      },
    );

    test('surfaces membership failures with a typed retry target', () async {
      final user = buildUser();
      final container = ProviderContainer(
        overrides: [
          watchUserProfileProvider.overrideWithValue(AsyncData(user)),
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchActiveOrganizerFollowsForUserProvider(
            user.uid,
          ).overrideWithValue(
            const AsyncError<List<OrganizerFollow>>('clubs', StackTrace.empty),
          ),
          watchSignedUpEventCardsProvider(
            user.uid,
          ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(dashboardHomeScreenStateProvider);
      expect(state.status, DashboardHomeScreenStatus.error);
      expect(state.error?.retryTarget, DashboardHomeRetryTarget.memberships);
      expect(state.error?.uid, user.uid);
      expect(state.error?.error, 'clubs');
    });

    test('normalizes provider loading waves into one loading state', () {
      final user = buildUser();
      final profileLoading = ProviderContainer(
        overrides: [
          watchUserProfileProvider.overrideWithValue(
            const AsyncLoading<UserProfile?>(),
          ),
        ],
      );
      final membershipsLoading = ProviderContainer(
        overrides: [
          watchUserProfileProvider.overrideWithValue(AsyncData(user)),
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchActiveOrganizerFollowsForUserProvider(
            user.uid,
          ).overrideWithValue(const AsyncLoading<List<OrganizerFollow>>()),
          watchSignedUpEventCardsProvider(
            user.uid,
          ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
        ],
      );
      addTearDown(profileLoading.dispose);
      addTearDown(membershipsLoading.dispose);

      expect(
        profileLoading.read(dashboardHomeScreenStateProvider).status,
        DashboardHomeScreenStatus.loading,
      );
      expect(
        membershipsLoading.read(dashboardHomeScreenStateProvider).status,
        DashboardHomeScreenStatus.loading,
      );
    });

    test('returns signed-in idle as a full live-layer state', () {
      final user = buildUser();
      var healthReads = 0;
      var recommendationReads = 0;
      final container = ProviderContainer(
        overrides: [
          dashboardNowProvider.overrideWithValue(DateTime(2026, 5, 13, 8)),
          watchUserProfileProvider.overrideWithValue(AsyncData(user)),
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchActiveOrganizerFollowsForUserProvider(
            user.uid,
          ).overrideWithValue(const AsyncData<List<OrganizerFollow>>([])),
          watchSignedUpEventCardsProvider(
            user.uid,
          ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          watchAttendedEventCardsProvider(
            user.uid,
          ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          // ignore: deprecated_member_use
          weeklyActivityProvider.overrideWith((ref) {
            healthReads++;
            throw StateError('Home must not subscribe to Health activity');
          }),
          watchReviewsByUserProvider(
            user.uid,
          ).overrideWithValue(const AsyncData<List<Review>>([])),
          exploreRecommendedEventsProvider(
            recommendationsQueryFor(user.uid, const []),
          ).overrideWith((ref) {
            recommendationReads++;
            throw StateError('Home reads no follows when the guest has none');
          }),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(dashboardHomeScreenStateProvider);
      expect(state.status, DashboardHomeScreenStatus.full);
      expect(healthReads, 0);
      expect(recommendationReads, 0);
      expect(state.notificationUid, user.uid);
      expect(
        dashboardHomeLiveStateFor(state, now: DateTime(2026, 5, 13, 8)),
        DashboardHomeLiveState.idle,
      );
    });

    test('returns full state with pinned header copy and followed clubs', () {
      final user = buildUser();
      var healthReads = 0;
      final event = buildEvent(startTime: DateTime(2026, 5, 14, 8));
      final followed = buildEvent(
        id: 'followed',
        organizerId: 'club-a',
        startTime: DateTime(2026, 5, 15, 19),
      );
      final container = ProviderContainer(
        overrides: [
          dashboardNowProvider.overrideWithValue(DateTime(2026, 5, 13, 8)),
          watchUserProfileProvider.overrideWithValue(AsyncData(user)),
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchActiveOrganizerFollowsForUserProvider(
            user.uid,
          ).overrideWithValue(
            AsyncData<List<OrganizerFollow>>([
              membership(organizerId: 'club-a', uid: user.uid),
            ]),
          ),
          watchSignedUpEventCardsProvider(
            user.uid,
          ).overrideWithValue(AsyncData(guestEventCardsOf([event]))),
          watchAttendedEventCardsProvider(
            user.uid,
          ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
          // ignore: deprecated_member_use
          weeklyActivityProvider.overrideWith((ref) {
            healthReads++;
            throw StateError('Home must not subscribe to Health activity');
          }),
          watchReviewsByUserProvider(
            user.uid,
          ).overrideWithValue(const AsyncData<List<Review>>([])),
          exploreRecommendedEventsProvider(
            recommendationsQueryFor(user.uid, const ['club-a']),
          ).overrideWithValue(AsyncData([recommendationCandidate(followed)])),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(dashboardHomeScreenStateProvider);
      expect(state.status, DashboardHomeScreenStatus.full);
      expect(healthReads, 0);
      expect(state.viewModel?.following.data?.map((e) => e.id), ['followed']);
      expect(
        state.header.title(_l10n, DateTime(2026, 6, 1, 9)),
        'Morning, Runner',
      );
      expect(state.followedOrganizerIds, ['club-a']);
      expect(state.viewModel?.nextEvent?.eventId, event.id);
    });
  });

  group('buildDashboardFullViewModel', () {
    test('selects the nearest upcoming event as nextEvent', () {
      final now = DateTime(2026, 4, 23, 9);
      final earlier = buildEvent(startTime: now.add(const Duration(hours: 2)));
      final later = buildEvent(
        id: 'later',
        startTime: now.add(const Duration(hours: 5)),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: guestEventCardsOf([later, earlier]),
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        now: now,
      );

      expect(viewModel.nextEvent?.eventId, earlier.id);
      expect(viewModel.upcomingEvents.map((event) => event.eventId), [
        earlier.id,
        later.id,
      ]);
    });

    test('filters past booked events out of upcomingEvents', () {
      final now = DateTime(2026, 4, 23, 9);
      final past = buildEvent(
        id: 'past',
        startTime: now.subtract(const Duration(hours: 2)),
      );
      final upcoming = buildEvent(
        id: 'upcoming',
        startTime: now.add(const Duration(hours: 2)),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: guestEventCardsOf([past, upcoming]),
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        now: now,
      );

      expect(viewModel.nextEvent?.eventId, 'upcoming');
      expect(viewModel.upcomingEvents.map((event) => event.eventId), [
        'upcoming',
      ]);
    });

    test('surfaces attended section errors and clears open windows', () {
      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        attendedEventsAsync: AsyncError<List<GuestEventCard>>(
          Exception('boom'),
          StackTrace.empty,
        ),
      );

      expect(viewModel.attendedEventsSection.hasError, isTrue);
      expect(viewModel.windowedEvents, isEmpty);
    });

    test('carries all open windows, ordered by soonest expiry', () {
      final now = DateTime(2026, 4, 23, 20);
      final older = buildEvent(
        id: 'older',
        checkedInCount: 1,
        startTime: now.subtract(const Duration(hours: 8)),
        endTime: now.subtract(const Duration(hours: 6)),
      );
      final latest = buildEvent(
        id: 'latest',
        checkedInCount: 1,
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 2)),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        attendedEventsAsync: AsyncData(guestEventCardsOf([older, latest])),
        now: now,
      );

      expect(viewModel.windowedEvents.map((window) => window.event.eventId), [
        older.id,
        latest.id,
      ]);
      expect(
        viewModel.windowedEvents.first.windowClosesAt,
        older.endTime.add(const Duration(hours: 24)),
      );
    });

    test('selects the latest attended event that has not been reviewed', () {
      final now = DateTime(2026, 4, 23, 20);
      final reviewedEvent = buildEvent(
        id: 'reviewed-event',
        startTime: now.subtract(const Duration(hours: 8)),
        endTime: now.subtract(const Duration(hours: 7)),
      );
      final pendingRun = buildEvent(
        id: 'pending-event',
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 3)),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        attendedEventsAsync: AsyncData(
          guestEventCardsOf([reviewedEvent, pendingRun]),
        ),
        reviewsByUserAsync: AsyncData<List<Review>>([
          buildReview(id: 'reviewed-event~runner-1', eventId: reviewedEvent.id),
        ]),
        now: now,
      );

      expect(viewModel.pendingReviewEvent?.eventId, 'pending-event');
    });

    test('asks for no review while the guest is still there', () {
      final now = DateTime(2026, 4, 23, 20);
      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        attendedEventsAsync: AsyncData(
          guestEventCardsOf([
            buildEvent(
              id: 'on',
              startTime: now.subtract(const Duration(hours: 1)),
              endTime: now.add(const Duration(hours: 1)),
            ),
          ]),
        ),
        now: now,
      );

      expect(viewModel.pendingReviewEvent, isNull);
    });

    test(
      'a booking stays next until its event ends, and can be checked in',
      () {
        final now = DateTime(2026, 4, 23, 20);
        final on = buildEvent(
          id: 'on',
          startTime: now.subtract(const Duration(minutes: 5)),
          endTime: now.add(const Duration(hours: 1)),
        );
        final late = buildDashboardFullViewModel(
          signedUpEvents: guestEventCardsOf([on]),
          uid: 'runner-1',
          attendedEventsAsync: const AsyncData([]),
          now: now,
        );
        expect(late.nextEvent?.eventId, 'on');
        expect(late.arrivalAction?.card.eventId, 'on');

        final checkedIn = buildDashboardFullViewModel(
          signedUpEvents: const [],
          uid: 'runner-1',
          attendedEventsAsync: AsyncData(guestEventCardsOf([on])),
          now: now,
        );
        expect(checkedIn.nextEvent?.eventId, 'on');
        expect(checkedIn.arrivalAction, isNull);
      },
    );

    test('a canceled event is neither next nor to check in to', () {
      final now = DateTime(2026, 4, 23, 20);
      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: guestEventCardsOf([
          buildEvent(
            id: 'off',
            startTime: now.add(const Duration(minutes: 5)),
            status: EventLifecycleStatus.cancelled,
          ),
        ]),
        uid: 'runner-1',
        attendedEventsAsync: const AsyncData([]),
        now: now,
      );
      expect(viewModel.nextEvent, isNull);
      expect(viewModel.arrivalAction, isNull);
    });

    test('asks for no review until the written ones are read', () {
      final now = DateTime(2026, 4, 23, 20);
      final attended = buildEvent(
        id: 'attended',
        startTime: now.subtract(const Duration(hours: 4)),
        endTime: now.subtract(const Duration(hours: 3)),
      );
      for (final reviews in <AsyncValue<List<Review>>>[
        const AsyncLoading(),
        AsyncError(Exception('boom'), StackTrace.empty),
      ]) {
        final viewModel = buildDashboardFullViewModel(
          signedUpEvents: const [],
          attendedEventsAsync: AsyncData(guestEventCardsOf([attended])),
          reviewsByUserAsync: reviews,
          now: now,
        );
        expect(viewModel.pendingReviewEvent, isNull);
      }
    });

    test('near you skips booked, started and followed events', () {
      final now = DateTime(2026, 5, 18, 10);
      final booked = buildEvent(
        id: 'booked',
        startTime: DateTime(2026, 5, 19, 8),
      );
      final started = buildEvent(
        id: 'started',
        startTime: DateTime(2026, 5, 18, 9),
      );
      final open = buildEvent(id: 'open', startTime: DateTime(2026, 5, 20, 19));
      final nextWeek = buildEvent(
        id: 'next-week',
        startTime: DateTime(2026, 5, 30, 19),
      );
      final followed = buildEvent(
        id: 'followed',
        organizerId: 'club-a',
        startTime: DateTime(2026, 5, 21, 19),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: guestEventCardsOf([booked]),
        uid: 'runner-1',
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        nearYouAsync: AsyncData([booked, started, open, nextWeek, followed]),
        followingAsync: AsyncData([followed, booked]),
        now: now,
      );

      expect(viewModel.nearYou.data?.map((event) => event.id), ['open']);
      expect(viewModel.following.data?.map((event) => event.id), ['followed']);
    });

    test('keeps near-you and following failures apart', () {
      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        nearYouAsync: const AsyncError<List<Event>>('near', StackTrace.empty),
        followingAsync: const AsyncLoading<List<Event>>(),
      );

      expect(viewModel.nearYou.hasError, isTrue);
      expect(viewModel.following.isLoading, isTrue);
    });

    test('reports the following module when it has events', () {
      final now = DateTime(2026, 5, 18, 10);
      final user = buildUser();
      final followed = buildEvent(
        id: 'followed',
        startTime: DateTime(2026, 5, 21, 19),
      );
      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: const [],
        uid: user.uid,
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        followingAsync: AsyncData([followed]),
        now: now,
      );
      final state = DashboardHomeScreenState.full(
        header: DashboardHomeHeaderModel.full(user: user),
        user: user,
        viewModel: viewModel,
        followedOrganizerIds: const ['club-1'],
      );

      expect(dashboardHomeModuleImpressionsFor(state), contains('following'));
    });

    test('selects self check-in during the event check-in window', () {
      final now = DateTime(2026, 4, 23, 8, 55);
      final event = buildEvent(
        id: 'check-in-event',
        bookedCount: 1,
        startTime: DateTime(2026, 4, 23, 9),
      );

      final viewModel = buildDashboardFullViewModel(
        signedUpEvents: guestEventCardsOf([event]),
        uid: 'runner-1',
        attendedEventsAsync: const AsyncData(<GuestEventCard>[]),
        now: now,
      );

      expect(viewModel.arrivalAction?.card.eventId, 'check-in-event');
    });
  });
}
