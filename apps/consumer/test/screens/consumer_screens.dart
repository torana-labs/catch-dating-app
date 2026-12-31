import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/practice_backend/app_screens.dart';

/// Every ending that shows another screen at the same address.
final consumerViews = <String, List<String>>{
  '/chats': [
    for (final view in chatsRouteView.values)
      '${chatsRouteView.key}=${view.name}',
  ],
};

/// As a guest who has booked, joined and been written to.
void sweepGuest(int part) => _sweep(part, person: 'guest');

/// As someone signed in who has booked, saved and joined nothing yet, so what
/// is only a guest's is elsewhere.
void sweepStranger(int part) => _sweep(
  part,
  person: 'stranger',
  elsewhere: const {
    '/app/booking/:eventId',
    '/chats/:matchId',
    '/cross-paths/invitations/:invitationId',
    '/events/:eventId/chat',
    '/events/:eventId/chat/people',
    '/events/:eventId/chat/people/:participantUid',
    '/organizers/:organizerId/events/:eventId/companion',
    '/you/forms/:responseId',
  },
);

void _sweep(
  int part, {
  required String person,
  Set<String> elsewhere = const {},
}) => sweepAppScreens(
  part: part,
  parts: 2,
  role: AppRole.consumer,
  router: consumerGoRouterProvider,
  topology: 'test/routing/router_topology_consumer.json',
  person: person,
  queries: const {'/app/booking/:eventId': '?payment=:paymentId'},
  views: consumerViews,
  elsewhere: elsewhere,
);
