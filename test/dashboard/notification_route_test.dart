import 'package:catch_dating_app/contexts/messaging/domain/activity_notification.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a notification with a chat routes to that chat', () {
    final notification = ActivityNotification(
      id: 'notification-1',
      uid: 'runner-2',
      type: ActivityNotificationType.match,
      title: 'New match',
      body: 'You and Rhea picked each other.',
      createdAt: DateTime.utc(2026, 8, 5),
      matchId: 'match-1',
    );

    expect(notificationRoute(notification), '/chats/match-1');
  });

  test('retired invitation notifications fall back to their event', () {
    final invitation = ActivityNotification(
      id: 'notification-3',
      uid: 'runner-2',
      type: ActivityNotificationType.crossPathsInvitation,
      title: 'Invitation',
      body: 'Rhea invited you.',
      createdAt: DateTime.utc(2026, 8, 5),
      invitationId: 'invitation-1',
    );

    expect(notificationRoute(invitation), isNull);
    expect(
      notificationRoute(
        invitation.copyWith(eventId: 'event-1', organizerId: 'organizer-1'),
      ),
      '/organizers/organizer-1/events/event-1',
    );
  });

  test('organizer updates route with their organizer identity', () {
    final update = ActivityNotification(
      id: 'notification-2',
      uid: 'runner-2',
      type: ActivityNotificationType.organizerUpdate,
      title: 'Organizer update',
      body: 'Meet at the west gate.',
      createdAt: DateTime.utc(2026, 8, 18),
      organizerId: 'organizer-1',
      postId: 'post-1',
    );
    final eventUpdate = update.copyWith(eventId: 'event-1');

    expect(notificationRoute(update), '/organizers/organizer-1');
    expect(
      notificationRoute(eventUpdate),
      '/organizers/organizer-1/events/event-1',
    );
  });
}
