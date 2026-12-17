// size-exemption: pre-existing; split before it grows further.

import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/payments/data/payment_repository.dart';
import 'package:catch_dating_app/pages/event/event_detail_screen.dart';
import 'package:catch_dating_app/pages/event/event_detail_view_model.dart';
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

      expect(
        find.text('Something went wrong. Please try again.'),
        findsWidgets,
      );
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

      expect(find.text('Event not found'), findsOneWidget);
      expect(find.text('This event is no longer available.'), findsOneWidget);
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
                event: buildEvent(
                  startTime: DateTime(2025, 4, 23, 18),
                  endTime: DateTime(2025, 4, 23, 19),
                ),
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
      expect(find.textContaining('Attendance matters'), findsOneWidget);
      expect(find.text('What to expect'), findsNothing);
      expect(find.text('Booking policy'), findsNothing);
    });
  });
}
