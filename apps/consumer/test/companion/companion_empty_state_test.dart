import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen_state.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart' show buildEvent;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final event = buildEvent();
  final eventPath = '/explore/${event.organizerId}/events/${event.id}';

  for (final (reason, known, button, place) in [
    (
      EventSuccessCompanionRouteReason.eventNotFound,
      false,
      'Find events',
      '/explore',
    ),
    (
      EventSuccessCompanionRouteReason.signedOut,
      true,
      'Sign in',
      Uri(
        path: '/auth',
        queryParameters: {'from': '$eventPath/companion'},
      ).toString(),
    ),
    (
      EventSuccessCompanionRouteReason.noBooking,
      true,
      'See the event',
      eventPath,
    ),
    (
      EventSuccessCompanionRouteReason.notReady,
      true,
      'See the event',
      eventPath,
    ),
  ]) {
    testWidgets('${reason.name} names the event and leads on', (tester) async {
      Widget blank(BuildContext _, GoRouterState _) => const SizedBox.shrink();
      final router = GoRouter(
        initialLocation: '/start',
        routes: [
          GoRoute(
            path: '/start',
            builder: (_, _) => CompanionUnavailableState(
              state: EventSuccessCompanionRouteState.message(
                reason: reason,
                title: 'Title',
                message: 'Message',
                event: known ? event : null,
              ),
              onRetry: () {},
            ),
          ),
          GoRoute(path: '/auth', builder: blank),
          GoRoute(
            path: '/explore',
            name: Routes.exploreScreen.name,
            builder: blank,
            routes: [
              GoRoute(
                path: ':organizerId/events/:eventId',
                name: Routes.eventDetailScreen.name,
                builder: blank,
                routes: [
                  GoRoute(
                    path: 'companion',
                    name: Routes.eventSuccessCompanionScreen.name,
                    builder: blank,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );
      await pumpFeatureUi(tester);

      expect(find.text(event.title), known ? findsOneWidget : findsNothing);
      await tester.tap(find.text(button));
      await pumpFeatureUi(tester);
      expect(router.state.uri.toString(), place);
    });
  }

  testWidgets('without a guide the door can still be checked in to', (
    tester,
  ) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CompanionUnavailableState(
          state: EventSuccessCompanionRouteState.message(
            reason: EventSuccessCompanionRouteReason.checkIn,
            title: 'Title',
            message: 'Message',
            event: event,
          ),
          onRetry: () {},
          checkIn: (onPressed: () => pressed++, busy: false, error: null),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Check in'));
    expect(pressed, 1);
  });
}
