import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    show FakeOrganizersRepository;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Someone who came to an event with an unfinished profile can still see that
/// they may review it or write to its host. Pressing either one opens what is
/// left of the profile, and then this page again.
void main() {
  final page = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );

  /// The page of an event [user] came to, an hour after it ended.
  Future<Event> open(
    WidgetTester tester,
    UserProfile user, {
    Object? messageError,
  }) async {
    final event = buildEvent(startTime: DateTime(2030, 6, 6, 7));
    final now = event.endTime.add(const Duration(hours: 1));
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => EventDetailScreen(
            enableMapNetworkTiles: false,
            organizerId: event.organizerId,
            eventId: event.id,
          ),
        ),
        GoRoute(
          path: Routes.onboardingScreen.path,
          builder: (_, state) => Text('${state.uri}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await pumpEventsTestApp(
      tester,
      Router.withConfig(config: router),
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => now)),
        fetchOrganizerProvider(
          event.organizerId,
        ).overrideWith((ref) async => buildOrganizer()),
        eventViewerStateProvider(
          event.id,
          'runner-1',
        ).overrideWithValue(AsyncData(viewerFixture())),
        watchCrossPathsEventConsentProvider(
          event.id,
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
        eventChatAccessProvider(event.id).overrideWithValue(
          const AsyncError(PermissionException('denied'), StackTrace.empty),
        ),
        eventDetailViewModelProvider(event.id).overrideWith(
          (ref) => AsyncData(
            EventDetailViewModel(
              page: buildEventPage(event),
              event: event,
              userProfile: user,
              reviews: const [],
              isAuthenticated: true,
              isHost: false,
              isSaved: false,
              participation: buildEventParticipation(
                event: event,
                uid: 'runner-1',
                status: EventParticipationStatus.attended,
              ),
            ),
          ),
        ),
        paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        organizersRepositoryProvider.overrideWithValue(
          FakeOrganizersRepository()..conversationError = messageError,
        ),
      ],
    );
    await pumpFeatureUi(tester);
    return event;
  }

  for (final (name, control) in [
    ('a review', find.byKey(ReviewKeys.writeReviewButton)),
    ('a message', find.text('Message')),
  ]) {
    testWidgets('$name opens the unfinished profile first', (tester) async {
      final event = await open(tester, buildUser());
      await tester.scrollUntilVisible(control, 300, scrollable: page);
      await tester.tap(control);
      await pumpFeatureUi(tester);

      expect(
        find.text(
          profileCompletionLocation(
            from: AppDeepLinks.inAppEventPath(
              organizerId: event.organizerId,
              eventId: event.id,
            ),
          ),
        ),
        findsOneWidget,
      );
    });
  }

  // The page says it, so the app does not also report it as a crash.
  testWidgets('a message that fails is said on the page', (tester) async {
    await open(
      tester,
      buildSocialReadyUser(),
      messageError: StateError('message failed'),
    );
    final message = find.text('Message');
    await tester.scrollUntilVisible(message, 300, scrollable: page);
    await tester.tap(message);
    await pumpFeatureUi(tester);

    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
  });
}
