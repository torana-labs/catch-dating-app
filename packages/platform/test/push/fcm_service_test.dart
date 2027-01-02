import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('chatRouteFromMessageData', () {
    test('returns the chat route when matchId is present', () {
      expect(
        chatRouteFromMessageData({'matchId': 'match-7'}),
        '/chats/match-7',
      );
    });

    test('returns null when matchId is missing', () {
      expect(chatRouteFromMessageData(const {}), isNull);
    });

    test('returns null when matchId is empty', () {
      expect(chatRouteFromMessageData({'matchId': ''}), isNull);
    });
  });

  group('eventCompanionRouteFromMessageData', () {
    test('returns the companion route for companion-ready notifications', () {
      expect(
        eventCompanionRouteFromMessageData({
          'type': 'eventCompanionReady',
          'organizerId': 'club-1',
          'eventId': 'event-7',
        }),
        '/organizers/club-1/events/event-7/companion',
      );
    });

    test('returns null for other event notifications', () {
      expect(
        eventCompanionRouteFromMessageData({
          'type': 'eventReminder',
          'organizerId': 'club-1',
          'eventId': 'event-7',
        }),
        isNull,
      );
    });
  });

  group('eventDetailRouteFromMessageData', () {
    tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

    test('a feedback request opens the event page with its review action', () {
      expect(
        routeFromMessageData({
          'type': 'eventFeedback',
          'organizerId': 'club-1',
          'eventId': 'event-7',
        }),
        '/organizers/club-1/events/event-7',
      );
    });

    test('the Host app ignores a feedback request', () {
      AppConfig.configureEntrypointRole(AppRole.host);
      expect(
        eventDetailRouteFromMessageData({
          'type': 'eventFeedback',
          'organizerId': 'club-1',
          'eventId': 'event-7',
        }),
        isNull,
      );
    });
  });

  group('crossPathsInvitationRouteFromMessageData', () {
    tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

    test('every push about an invitation opens it, until the two can chat', () {
      const push = {'type': 'crossPathsInvitation', 'invitationId': 'inv-1'};
      expect(
        routeFromMessageData({...push, 'eventId': 'event-7'}),
        '/cross-paths/invitations/inv-1',
      );
      expect(routeFromMessageData({...push, 'matchId': 'm-1'}), '/chats/m-1');
      AppConfig.configureEntrypointRole(AppRole.host);
      expect(routeFromMessageData(push), isNull);
    });
  });

  group('exploreRouteFromMessageData', () {
    tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

    test('the weekly round-up opens Explore in the guest app only', () {
      expect(routeFromMessageData({'type': 'weeklyRoundup'}), '/organizers');
      AppConfig.configureEntrypointRole(AppRole.host);
      expect(routeFromMessageData({'type': 'weeklyRoundup'}), isNull);
    });
  });

  group('hostOrganizerPaymentsRouteFromMessageData', () {
    tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

    for (final (type, screen) in [
      ('organizerBillIssued', 'bill'),
      ('organizerRazorpayRevoked', 'payments'),
    ]) {
      test('a $type notice opens the $screen screen in the Host app', () {
        AppConfig.configureEntrypointRole(AppRole.host);
        expect(
          routeFromMessageData({'type': type, 'organizerId': 'club-1'}),
          '/host/organizers/$screen?organizerId=club-1',
        );
      });

      test('the consumer app ignores a $type notice', () {
        expect(
          hostOrganizerPaymentsRouteFromMessageData({
            'type': type,
            'organizerId': 'club-1',
          }),
          isNull,
        );
      });
    }
  });

  group('hostOrganizerAgentsRouteFromMessageData', () {
    tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

    for (final type in ['agentApprovalAsked', 'agentUnusualReading']) {
      test('a $type notice opens Connected agents in the Host app only', () {
        final data = {'type': type, 'organizerId': 'club-1'};
        expect(routeFromMessageData(data), isNull);
        AppConfig.configureEntrypointRole(AppRole.host);
        expect(
          routeFromMessageData(data),
          '/host/organizer?organizerId=club-1&tab=agents',
        );
        expect(routeFromMessageData({'type': type}), isNull);
      });
    }
  });

  group('eventChatRouteFromMessageData', () {
    test('routes a validated room payload for either app role', () {
      expect(
        eventChatRouteFromMessageData({
          'type': 'eventChatMessage',
          'eventId': 'event-7',
        }),
        '/events/event-7/chat',
      );
    });

    test('fails closed on missing or unsafe event id, even with match id', () {
      for (final eventId in [
        null,
        '',
        '.',
        '..',
        '../other',
        'a/b',
        ' event-7',
        'event-7 ',
        'event\\7',
      ]) {
        expect(
          routeFromMessageData({
            'type': 'eventChatMessage',
            'eventId': eventId,
            'matchId': 'match-7',
          }),
          isNull,
        );
      }
    });
  });

  group('routeFromMessageData', () {
    test('keeps chat notification routing intact', () {
      expect(routeFromMessageData({'matchId': 'match-7'}), '/chats/match-7');
    });

    test('routes companion-ready notifications', () {
      expect(
        routeFromMessageData({
          'type': 'eventCompanionReady',
          'organizerId': 'club-1',
          'eventId': 'event-7',
        }),
        '/organizers/club-1/events/event-7/companion',
      );
    });
  });

  group('navigateToMessageRoute', () {
    late GoRouter router;

    setUp(() {
      router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const SizedBox(),
            routes: [
              GoRoute(
                path: 'chats/:matchId',
                builder: (context, state) =>
                    Text(state.pathParameters['matchId']!),
              ),
              GoRoute(
                path: 'events/:eventId/chat',
                builder: (context, state) =>
                    Text('Room ${state.pathParameters['eventId']}'),
              ),
              GoRoute(
                path: 'organizers/:organizerId/events/:eventId/companion',
                builder: (context, state) => Text(
                  'Companion ${state.pathParameters['organizerId']} '
                  '${state.pathParameters['eventId']}',
                ),
              ),
            ],
          ),
        ],
      );
    });

    tearDown(() {
      router.dispose();
    });

    testWidgets('navigates when chat data is valid', (tester) async {
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpFeatureUi(tester);

      navigateToMessageRoute(router, {'matchId': 'match-7'});
      await pumpFeatureUi(tester);

      expect(find.text('match-7'), findsOneWidget);
    });

    testWidgets('navigates when companion data is valid', (tester) async {
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpFeatureUi(tester);

      navigateToMessageRoute(router, {
        'type': 'eventCompanionReady',
        'organizerId': 'club-1',
        'eventId': 'event-7',
      });
      await pumpFeatureUi(tester);

      expect(find.text('Companion club-1 event-7'), findsOneWidget);
    });

    testWidgets('navigates to validated event room payload', (tester) async {
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpFeatureUi(tester);
      navigateToMessageRoute(router, {
        'type': 'eventChatMessage',
        'eventId': 'event-7',
      });
      await pumpFeatureUi(tester);
      expect(find.text('Room event-7'), findsOneWidget);
    });

    testWidgets('does nothing when chat data is invalid', (tester) async {
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await pumpFeatureUi(tester);

      navigateToMessageRoute(router, const {});
      await pumpFeatureUi(tester);

      expect(find.text('match-7'), findsNothing);
    });
  });
}
