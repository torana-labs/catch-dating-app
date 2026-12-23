import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_discovery/domain/saved_event.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_detail_controller.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _page = buildEventPage(buildEvent());

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  group('buildEventDetailViewModel', () {
    test('does not derive guest actions before auth resolves', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: const AsyncData(null),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: null,
        isAuthenticated: false,
        authResolved: false,
      );

      expect(result.isLoading, isTrue);
    });

    test('returns loading while any dependency is still loading', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: const AsyncLoading(),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.isLoading, isTrue);
    });

    test('consumer owner relationship suppresses attendee actions', () {
      final event = buildEvent();
      final user = buildUser();
      final review = buildReview(reviewerUserId: 'runner-2');

      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(event),
        userProfileAsync: AsyncData(user),
        reviewsAsync: AsyncData([review]),
        organizerAsync: AsyncData(buildOrganizer(hostUserId: 'runner-1')),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      final value = result.requireValue;
      expect(value, isNotNull);
      expect(value!.event, event);
      expect(value.userProfile, user);
      expect(value.reviews, [review]);
      expect(value.isHost, isTrue);
      expect(value.isSaved, isFalse);
      expect(value.participation, isNull);
    });

    test('host role derives host event detail state', () {
      AppConfig.configureEntrypointRole(AppRole.host);

      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser(uid: 'host-1')),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'host-1',
        isAuthenticated: true,
      );

      expect(result.requireValue!.isHost, isTrue);
    });

    test(
      'host role waits for club ownership before rendering detail state',
      () {
        AppConfig.configureEntrypointRole(AppRole.host);

        final result = buildEventDetailViewModel(
          pageAsync: AsyncData(_page),
          eventAsync: AsyncData(buildEvent()),
          userProfileAsync: AsyncData(buildUser(uid: 'host-1')),
          reviewsAsync: const AsyncData(<Review>[]),
          organizerAsync: const AsyncLoading(),
          savedEventAsync: const AsyncData(null),
          participationAsync: const AsyncData(null),
          currentUid: 'host-1',
          isAuthenticated: true,
        );

        expect(result.isLoading, isTrue);
      },
    );

    test(
      'host role surfaces club errors before falling back to consumer state',
      () {
        AppConfig.configureEntrypointRole(AppRole.host);

        final result = buildEventDetailViewModel(
          pageAsync: AsyncData(_page),
          eventAsync: AsyncData(buildEvent()),
          userProfileAsync: AsyncData(buildUser(uid: 'host-1')),
          reviewsAsync: const AsyncData(<Review>[]),
          organizerAsync: AsyncError(
            StateError('club failed'),
            StackTrace.empty,
          ),
          savedEventAsync: const AsyncData(null),
          participationAsync: const AsyncData(null),
          currentUid: 'host-1',
          isAuthenticated: true,
        );

        expect(result.hasError, isTrue);
        expect(result.error, isA<StateError>());
      },
    );

    test('consumer detail surfaces organizer authority failures', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncError(StateError('club failed'), StackTrace.empty),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('without a page, an event opens for whoever may still see it', () {
      final event = buildEvent();
      final listed = buildOrganizer();
      final hidden = listed.copyWith(
        appVisibility: OrganizerAppVisibility.hidden,
      );
      EventDetailViewModel? open(
        EventPage? page,
        Organizer organizer, {
        EventParticipationStatus? status,
      }) => buildEventDetailViewModel(
        pageAsync: AsyncData(page),
        eventAsync: AsyncData(event),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(organizer),
        savedEventAsync: const AsyncData(null),
        participationAsync: AsyncData(
          status == null
              ? null
              : buildEventParticipation(
                  event: event,
                  uid: 'runner-1',
                  status: status,
                ),
        ),
        currentUid: 'runner-1',
        isAuthenticated: true,
      ).value;

      // Whether a hidden organizer has a page is the server's decision.
      expect(open(_page, hidden)?.page, _page);
      // Published a moment ago: the event is there before its page.
      expect(open(null, listed)?.event, event);
      expect(open(null, hidden), isNull);
      // A place outlives the listing: they still check in or cancel.
      for (final status in [
        EventParticipationStatus.signedUp,
        EventParticipationStatus.waitlisted,
      ]) {
        expect(open(null, hidden, status: status)?.event, event);
      }
      expect(
        open(null, hidden, status: EventParticipationStatus.cancelled),
        isNull,
      );
    });

    test("the Host app shows its own team a draft's page", () {
      AsyncValue<EventDetailViewModel?> opened(AppRole role) =>
          buildEventDetailViewModel(
            pageAsync: AsyncData(_page),
            // A guest-safe read of a draft event finds nothing.
            eventAsync: const AsyncData(null),
            userProfileAsync: AsyncData(buildUser(uid: 'host-1')),
            reviewsAsync: const AsyncData(<Review>[]),
            organizerAsync: AsyncData(buildOrganizer()),
            savedEventAsync: const AsyncData(null),
            participationAsync: const AsyncData(null),
            currentUid: 'host-1',
            isAuthenticated: true,
            appRole: role,
          );

      final host = opened(AppRole.host).requireValue!;
      expect(host.page, _page);
      expect(host.event, isNull);
      expect(host.isHost, isTrue);
      expect(opened(AppRole.consumer).requireValue, isNull);
    });

    test('surfaces page record errors', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncError(StateError('page failed'), StackTrace.empty),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: const AsyncData(null),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: null,
        isAuthenticated: false,
      );

      expect(result.hasError, isTrue);
    });

    test('host runtime may preview an event for a hidden organizer', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser(uid: 'host-1')),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(
          buildOrganizer().copyWith(
            appVisibility: OrganizerAppVisibility.hidden,
          ),
        ),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'host-1',
        isAuthenticated: true,
        appRole: AppRole.host,
      );

      expect(result.requireValue, isNotNull);
      expect(result.requireValue!.isHost, isTrue);
    });

    test('host runtime denies an event owned by another organizer', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser(uid: 'other-host')),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer(hostUserId: 'owner-1')),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'other-host',
        isAuthenticated: true,
        appRole: AppRole.host,
      );

      expect(result.value, isNull);
    });

    test('returns saved state from the saved event relationship doc', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: AsyncData(
          SavedEvent(
            id: savedEventId(uid: 'runner-1', eventId: 'event-1'),
            uid: 'runner-1',
            eventId: 'event-1',
            savedAt: DateTime(2026),
          ),
        ),
        currentUid: 'runner-1',
        isAuthenticated: true,
        participationAsync: const AsyncData(null),
      );

      expect(result.requireValue!.isSaved, isTrue);
    });

    test('returns participation state from the event participation edge', () {
      final participation = _participation(
        eventId: 'event-1',
        uid: 'runner-1',
        status: EventParticipationStatus.signedUp,
      );

      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: AsyncData(participation),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.requireValue!.participation, participation);
    });

    test('returns null data when the event does not exist', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: const AsyncData(null),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.value, isNull);
    });

    test('returns data with null userProfile when user is authenticated and '
        'the app user stream yields null', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: const AsyncData(null),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.requireValue, isNotNull);
      expect(result.requireValue!.userProfile, isNull);
    });

    test('surfaces event stream errors', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncError(StateError('event failed'), StackTrace.empty),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('surfaces app user stream errors', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncError(
          StateError('user failed'),
          StackTrace.empty,
        ),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('surfaces review stream errors instead of swallowing them', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: AsyncError(
          StateError('reviews failed'),
          StackTrace.empty,
        ),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('fails closed when saved state cannot be resolved', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: AsyncError(
          StateError('saved event failed'),
          StackTrace.empty,
        ),
        participationAsync: const AsyncData(null),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test('fails closed when participation state cannot be resolved', () {
      final result = buildEventDetailViewModel(
        pageAsync: AsyncData(_page),
        eventAsync: AsyncData(buildEvent()),
        userProfileAsync: AsyncData(buildUser()),
        reviewsAsync: const AsyncData(<Review>[]),
        organizerAsync: AsyncData(buildOrganizer()),
        savedEventAsync: const AsyncData(null),
        participationAsync: AsyncError(
          StateError('participation failed'),
          StackTrace.empty,
        ),
        currentUid: 'runner-1',
        isAuthenticated: true,
      );

      expect(result.hasError, isTrue);
      expect(result.error, isA<StateError>());
    });

    test(
      'provider wires together the event, user, and reviews streams',
      () async {
        final event = buildEvent(id: 'event-77');
        final user = buildUser(uid: 'runner-77');
        final review = buildReview(eventId: 'event-77');
        final page = buildEventPage(event);
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-77')),
            watchEventPageProvider(
              event.id,
            ).overrideWith((ref) => Stream.value(page)),
            watchEventProvider(
              event.id,
            ).overrideWith((ref) => Stream.value(event)),
            watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
            fetchOrganizerProvider(event.organizerId).overrideWith(
              (ref) async => buildOrganizer(hostUserId: 'host-77'),
            ),
            watchReviewsForEventProvider(
              event.id,
            ).overrideWith((ref) => Stream.value([review])),
            watchSavedEventProvider(
              user.uid,
              event.id,
            ).overrideWith((ref) => Stream.value(null)),
            watchEventParticipationProvider(
              event.id,
              user.uid,
            ).overrideWith((ref) => Stream.value(null)),
            watchOrganizerFollowProvider(
              event.organizerId,
              user.uid,
            ).overrideWith((ref) => Stream.value(null)),
          ],
        );
        addTearDown(container.dispose);
        final subscription = container.listen(
          eventDetailViewModelProvider(event.id),
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        await container.read(watchEventPageProvider(event.id).future);
        await container.read(watchEventProvider(event.id).future);
        await container.read(watchUserProfileProvider.future);
        await container.read(watchReviewsForEventProvider(event.id).future);
        await container.read(
          watchSavedEventProvider(user.uid, event.id).future,
        );
        await container.read(
          watchEventParticipationProvider(event.id, user.uid).future,
        );
        await container.read(
          watchOrganizerFollowProvider(event.organizerId, user.uid).future,
        );
        await container.pump();
        await container.pump();

        final value = subscription.read().requireValue;
        expect(value, isNotNull);
        expect(value!.page, page);
        expect(value.event, event);
        expect(value.userProfile, user);
        expect(value.reviews, [review]);
        expect(value.isHost, isFalse);
        expect(value.isSaved, isFalse);
        expect(value.participation, isNull);
      },
    );
  });

  group('EventDetailController', () {
    test('saves an unsaved event and returns the new saved state', () async {
      final repository = FakeSavedEventRepository();
      final container = ProviderContainer(
        overrides: [savedEventRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final nowSaved = await container
          .read(eventDetailControllerProvider.notifier)
          .toggleSavedEvent(
            event: buildEvent(id: 'event-9'),
            userProfile: buildUser(uid: 'runner-9'),
            isSaved: false,
          );

      expect(nowSaved, isTrue);
      expect(repository.savedUid, 'runner-9');
      expect(repository.savedEventId, 'event-9');
      expect(repository.unsavedEventId, isNull);
    });

    test('unsaves a saved event and returns the new saved state', () async {
      final repository = FakeSavedEventRepository();
      final container = ProviderContainer(
        overrides: [savedEventRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final nowSaved = await container
          .read(eventDetailControllerProvider.notifier)
          .toggleSavedEvent(
            event: buildEvent(id: 'event-10'),
            userProfile: buildUser(uid: 'runner-10'),
            isSaved: true,
          );

      expect(nowSaved, isFalse);
      expect(repository.unsavedUid, 'runner-10');
      expect(repository.unsavedEventId, 'event-10');
      expect(repository.savedEventId, isNull);
    });

    test(
      'records invite-link opens through the event repository seam',
      () async {
        final repository = FakeEventRepository();
        final container = ProviderContainer(
          overrides: [
            eventRepositoryProvider.overrideWith((ref) => repository),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(eventDetailControllerProvider.notifier)
            .recordInviteLinkOpenBestEffort(
              eventId: 'event-11',
              inviteLinkId: 'invite-11',
            );

        expect(repository.recordedInviteOpenEventId, 'event-11');
        expect(repository.recordedInviteOpenLinkId, 'invite-11');
      },
    );

    test(
      'logs but does not surface invite-link attribution failures',
      () async {
        final repository = FakeEventRepository()
          ..recordInviteOpenError = StateError('attribution failed');
        final errorLogger = _RecordingErrorLogger();
        final container = ProviderContainer(
          overrides: [
            eventRepositoryProvider.overrideWith((ref) => repository),
            errorLoggerProvider.overrideWithValue(errorLogger),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(eventDetailControllerProvider.notifier)
            .recordInviteLinkOpenBestEffort(
              eventId: 'event-12',
              inviteLinkId: 'invite-12',
            );

        expect(repository.recordedInviteOpenEventId, isNull);
        expect(repository.recordedInviteOpenLinkId, isNull);
        expect(errorLogger.loggedExceptions, hasLength(1));
        expect(
          errorLogger.loggedExceptions.single.message,
          contains('Unable to record invite link open best effort'),
        );
      },
    );
  });
}

class _RecordingErrorLogger extends ErrorLogger {
  _RecordingErrorLogger()
    : super(crashReporter: null, shouldReportErrors: false);

  final List<AppException> loggedExceptions = [];

  @override
  void logAppException(AppException exception) {
    loggedExceptions.add(exception);
  }

  @override
  void log({
    required LogLevel level,
    required String message,
    Object? error,
    StackTrace? stackTrace,
    Map<String, String>? context,
  }) {}
}

EventParticipation _participation({
  required String eventId,
  required String uid,
  required EventParticipationStatus status,
}) {
  final now = DateTime(2026);
  return EventParticipation(
    id: eventParticipationId(eventId: eventId, uid: uid),
    eventId: eventId,
    organizerId: 'club-1',
    uid: uid,
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}
