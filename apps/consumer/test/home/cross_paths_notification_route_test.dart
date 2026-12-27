import 'package:catch_consumer_app/home/notification_route.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'pending invitations route to detail and accepted plans route to chat',
    () {
      final pending = ActivityNotification(
        id: 'notification-1',
        uid: 'runner-2',
        type: ActivityNotificationType.crossPathsInvitation,
        title: 'Invitation',
        body: 'Rhea invited you.',
        createdAt: DateTime.utc(2026, 8, 5),
        invitationId: 'invitation-1',
      );
      final accepted = pending.copyWith(
        type: ActivityNotificationType.crossPathsInvitationAccepted,
        matchId: 'plan-1',
      );

      expect(
        notificationRoute(pending),
        '/cross-paths/invitations/invitation-1',
      );
      expect(notificationRoute(accepted), '/chats/plan-1');
    },
  );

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

  test('the weekly round-up opens Explore', () {
    final roundup = ActivityNotification(
      id: 'organizerUpdate_weeklyRoundup_2026-12-31',
      uid: 'guest-1',
      type: ActivityNotificationType.organizerUpdate,
      title: '9 plans in Mumbai this week',
      body: '4 runs, 3 dinners and 2 more. Open Explore to pick one.',
      createdAt: DateTime.utc(2026, 12, 31),
    );

    expect(notificationRoute(roundup), '/organizers');
  });
}
