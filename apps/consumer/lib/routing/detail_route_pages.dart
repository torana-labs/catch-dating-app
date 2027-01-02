part of 'consumer_router.dart';

EventDetailScreen _eventDetailScreen(GoRouterState state) {
  final extra = eventDetailRouteExtra(state);
  return EventDetailScreen(
    organizerId: state.pathParameters['organizerId']!,
    eventId: state.pathParameters['eventId']!,
    inviteCode: state.uri.queryParameters['invite'],
    inviteLinkId:
        state.uri.queryParameters['il'] ??
        state.uri.queryParameters['inviteLinkId'],
    invitedTo: state.uri.queryParameters[AppDeepLinks.teamParam],
    opensReview: state.uri.queryParameters[AppDeepLinks.reviewParam] == '1',
    initialEvent: extra.initialEvent,
    heroTag: extra.heroTag,
    attribution: extra.attribution,
  );
}
