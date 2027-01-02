import 'package:catch_consumer_app/home/notifications_list_state.dart';
import 'package:catch_consumer_app/home/notifications_list_view_model.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('NotificationsListState', () {
    test('groups visible rows with an injected clock', () {
      final now = DateTime(2026, 5, 16, 12);
      final state = buildNotificationsListState(
        l10n: _l10n,
        uid: const AsyncData<String?>('runner-1'),
        notifications: AsyncData<List<ActivityNotification>>([
          _activityNotification(
            id: 'today',
            uid: 'runner-1',
            title: 'Today catch',
            createdAt: DateTime(2026, 5, 16, 10),
          ),
          _activityNotification(
            id: 'yesterday',
            uid: 'runner-1',
            title: 'Yesterday catch',
            createdAt: DateTime(2026, 5, 15, 18),
            readAt: DateTime(2026, 5, 16, 8),
          ),
          _activityNotification(
            id: 'week',
            uid: 'runner-1',
            title: 'This week catch',
            createdAt: DateTime(2026, 5, 12, 9),
          ),
          _activityNotification(
            id: 'earlier',
            uid: 'runner-1',
            title: 'Earlier catch',
            createdAt: DateTime(2026, 5, 1, 9),
          ),
          _activityNotification(
            id: 'hidden-message',
            uid: 'runner-1',
            type: ActivityNotificationType.message,
            title: 'Hidden message',
            createdAt: DateTime(2026, 5, 16, 11),
          ),
        ]),
        now: now,
        markAllReadPending: true,
      );

      final content = state as NotificationsContent;
      expect(content.groups.map((group) => group.label), [
        'Today',
        'Yesterday',
        'This week',
        'Earlier',
      ]);
      expect(content.groups.first.rows.single.title, 'Today catch');
      expect(content.groups.first.rows.single.timeLabel, '2h');
      expect(content.groups.first.rows.single.route, '/chats/match-1');
      expect(content.visibleNotifications, hasLength(4));
      expect(content.unreadNotifications, hasLength(3));
      // While that saves, everything already reads as read.
      expect(content.showMarkAllReadAction, isFalse);
      expect(
        content.groups.expand((g) => g.rows).any((r) => r.isUnread),
        isFalse,
      );
      expect(content.groups.last.rows.single.timeLabel, '1 May');
    });
  });
}

ActivityNotification _activityNotification({
  required String id,
  required String uid,
  ActivityNotificationType type = ActivityNotificationType.match,
  String title = 'You picked each other',
  String body = 'You and Runner Two matched. Say hi!',
  String? organizerId,
  String? postId,
  String? eventId,
  DateTime? createdAt,
  DateTime? readAt,
}) {
  return ActivityNotification(
    id: id,
    uid: uid,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt ?? DateTime(2026, 5, 16, 10),
    readAt: readAt,
    matchId: type == ActivityNotificationType.match ? 'match-1' : null,
    eventId: eventId,
    organizerId: organizerId,
    postId: postId,
  );
}
