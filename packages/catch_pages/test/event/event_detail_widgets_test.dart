// size-exemption: pre-existing; split before it grows further.

import 'package:catch_events/domain/event.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    show FakeOrganizersRepository;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('EventDetailScreen', () {
    test('stores the route arguments', () {
      final event = buildEvent();
      final screen = EventDetailScreen(
        enableMapNetworkTiles: false,
        organizerId: 'club-1',
        eventId: 'event-1',
        initialEvent: event,
      );

      expect(screen.organizerId, 'club-1');
      expect(screen.eventId, 'event-1');
      expect(screen.initialEvent, event);
    });

    testWidgets('renders the loading state', (tester) async {
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider(
            'event-1',
          ).overrideWith((ref) => const AsyncLoading()),
        ],
      );

      expect(find.byType(CatchScreen), findsOneWidget);
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('renders the error state', (tester) async {
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider('event-1').overrideWith(
            (ref) => AsyncError(StateError('boom'), StackTrace.empty),
          ),
        ],
      );

      expect(find.text('We couldn’t load this event'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('renders the missing state', (tester) async {
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider(
            'event-1',
          ).overrideWith((ref) => const AsyncData(null)),
        ],
      );

      expect(find.text('This event isn’t here anymore'), findsOneWidget);
      expect(find.text('Go back'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('renders the offline state with recovery', (tester) async {
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider('event-1').overrideWith(
            (ref) => AsyncError(
              StateError('No network connection for Event Detail'),
              StackTrace.empty,
            ),
          ),
        ],
      );

      expect(find.byType(CatchScreen), findsOneWidget);
      final body = tester.widget<CatchErrorState>(find.byType(CatchErrorState));
      expect(body.onRetry, isNotNull);
    });

    testWidgets('renders the loaded state', (tester) async {
      final event = buildEvent(
        startTime: DateTime(2099, 4, 22, 18),
        endTime: DateTime(2099, 4, 22, 19),
      );
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider('event-1').overrideWith(
            (ref) => AsyncData(
              EventDetailViewModel(
                page: buildEventPage(event, included: 'Coffee after the run.'),
                event: event,
                userProfile: buildUser(),
                reviews: const [],
                isAuthenticated: true,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        ],
      );

      expect(find.text('Wednesday Evening Run'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Good to know'),
        400,
        scrollable: verticalScroll(const ValueKey('event_detail.scroll_view')),
      );
      expect(find.text('Coffee after the run.'), findsOneWidget);
      expect(find.text('What to expect'), findsNothing);
      expect(find.text('Booking policy'), findsNothing);
    });

    testWidgets('an event that is over says so and takes no bookings', (
      tester,
    ) async {
      final event = buildEvent(
        startTime: DateTime(2025, 4, 23, 18),
        endTime: DateTime(2025, 4, 23, 19),
      );
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        viewerState: viewerFixture(reason: 'past'),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider('event-1').overrideWith(
            (ref) => AsyncData(
              EventDetailViewModel(
                page: buildEventPage(
                  event,
                  organizer: buildOrganizer(),
                  included: 'Coffee after the run.',
                ),
                event: event,
                userProfile: buildUser(),
                reviews: const [],
                isAuthenticated: true,
                isHost: false,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
          paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        ],
      );
      await tester.pump();

      expect(find.text('Wednesday Evening Run'), findsOneWidget);
      expect(find.text('This event has ended'), findsOneWidget);
      expect(find.text('Good to know', skipOffstage: false), findsNothing);
      expect(find.byType(CatchDock), findsNothing);
    });

    testWidgets('keeps the tapped event in view while it loads', (
      tester,
    ) async {
      final event = buildEvent(name: 'Sunrise 5K');
      await pumpEventsTestApp(
        tester,
        EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: event.organizerId,
          eventId: event.id,
          initialEvent: event,
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider(
            event.id,
          ).overrideWith((ref) => const AsyncLoading()),
        ],
      );

      expect(find.text('Sunrise 5K'), findsWidgets);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });

    testWidgets('tells a host what a draft still needs', (tester) async {
      AppConfig.configureEntrypointRole(AppRole.host);
      addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
      await pumpEventsTestApp(
        tester,
        const EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: 'club-1',
          eventId: 'event-1',
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider(
            'event-1',
            draftOf: 'club-1',
          ).overrideWith((ref) => const AsyncData(null)),
        ],
      );

      expect(find.text('Nothing to preview yet'), findsOneWidget);
      expect(find.text('Add the place, time and price first.'), findsOneWidget);
      expect(find.text('Edit event'), findsOneWidget);
      expect(find.text('Event not found'), findsNothing);
    });

    testWidgets('shows a draft without anything to book or share', (
      tester,
    ) async {
      AppConfig.configureEntrypointRole(AppRole.host);
      addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
      final event = buildEvent(name: 'Sunrise 5K');
      await pumpEventsTestApp(
        tester,
        EventDetailScreen(
          enableMapNetworkTiles: false,
          organizerId: event.organizerId,
          eventId: event.id,
        ),
        overrides: [
          organizersRepositoryProvider.overrideWithValue(
            FakeOrganizersRepository(),
          ),
          eventDetailViewModelProvider(
            event.id,
            draftOf: event.organizerId,
          ).overrideWith(
            (ref) => AsyncData(
              EventDetailViewModel(
                page: buildEventPage(event),
                event: null,
                userProfile: buildUser(),
                reviews: const [],
                isAuthenticated: true,
                isHost: true,
                isSaved: false,
                participation: null,
              ),
            ),
          ),
        ],
      );

      expect(find.text('Sunrise 5K'), findsWidgets);
      expect(find.byKey(const ValueKey('event-detail-share')), findsNothing);
      expect(find.byKey(const ValueKey('event-detail-save')), findsNothing);
      expect(find.byType(CatchDock), findsNothing);
    });

    for (final (hasChat, places) in [(true, 1), (false, 0)]) {
      testWidgets(
        'a guest ${hasChat ? 'with' : 'without'} a chat sees $places way in',
        (tester) async {
          final event = buildEvent();
          await pumpEventsTestApp(
            tester,
            EventDetailScreen(
              enableMapNetworkTiles: false,
              organizerId: event.organizerId,
              eventId: event.id,
            ),
            overrides: [
              organizersRepositoryProvider.overrideWithValue(
                FakeOrganizersRepository(),
              ),
              eventChatAccessProvider(event.id).overrideWithValue(
                hasChat
                    ? AsyncData(_chatAccess(event))
                    : const AsyncError(
                        PermissionException('denied'),
                        StackTrace.empty,
                      ),
              ),
              eventDetailViewModelProvider(event.id).overrideWith(
                (ref) => AsyncData(
                  EventDetailViewModel(
                    page: buildEventPage(event),
                    event: event,
                    userProfile: buildUser(),
                    reviews: const [],
                    isAuthenticated: true,
                    isHost: false,
                    isSaved: false,
                    participation: null,
                  ),
                ),
              ),
              paymentRepositoryProvider.overrideWithValue(
                FakePaymentRepository(),
              ),
            ],
          );
          await tester.pump();

          expect(
            find.text('Event chat', skipOffstage: false),
            findsNWidgets(places),
          );
        },
      );
    }
  });
}

EventChatAccess _chatAccess(Event event) => EventChatAccess(
  eventId: event.id,
  title: event.title,
  organizerId: event.organizerId,
  roomStatus: 'open',
  roomRevision: 1,
  membershipStatus: 'joined',
  membershipRevision: 1,
  canManage: false,
  canJoin: true,
  canReadMessages: true,
  profileClaimRequired: false,
  termsVersion: 'test',
);
