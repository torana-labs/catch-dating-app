import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_platform/routing/route_contract.dart';

/// The deep-link path an Activity row opens, or null when it opens nothing.
String? notificationRoute(ActivityNotification notification) {
  if (notification.matchId case final matchId?) {
    return Routes.chatScreen.path.replaceFirst(':matchId', matchId);
  }
  if (notification.invitationId case final invitationId?) {
    return Routes.crossPathsInvitationScreen.path.replaceFirst(
      ':invitationId',
      invitationId,
    );
  }
  final organizerId = notification.organizerId;
  if (notification.eventId case final eventId? when organizerId != null) {
    return Routes.eventDetailScreen.path
        .replaceFirst(':organizerId', organizerId)
        .replaceFirst(':eventId', eventId);
  }
  if (organizerId != null) {
    return Routes.organizerDetailScreen.path.replaceFirst(
      ':organizerId',
      organizerId,
    );
  }
  // An update from no organizer is the weekly round-up of a city's plans.
  return notification.type == ActivityNotificationType.organizerUpdate
      ? Routes.exploreScreen.path
      : null;
}
