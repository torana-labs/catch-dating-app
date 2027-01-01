import 'package:catch_consumer_app/home/notification_route.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The guest's activity as the page lists it: rows by day, and what is unread.
class NotificationsListState {
  /// While [markingAllRead] saves, everything already reads as read; a failure
  /// brings the dots and the action back.
  factory NotificationsListState(
    List<ActivityNotification> notifications, {
    required DateTime now,
    required AppLocalizations l10n,
    bool markingAllRead = false,
  }) => NotificationsListState._(
    groups: groupNotificationRows(
      notificationRowsFromNotifications(
        notifications,
        now: now,
        l10n: l10n,
        routeFor: notificationRoute,
        markingAllRead: markingAllRead,
      ),
      now: now,
      l10n: l10n,
    ),
    unread: [
      for (final notification in notifications)
        if (notification.isVisibleInActivity &&
            notification.isUnread &&
            !markingAllRead)
          notification,
    ],
  );

  const NotificationsListState._({required this.groups, required this.unread});

  /// Stand-in rows for the page while it loads.
  static final sample = NotificationsListState._(
    groups: [
      NotificationDayGroup(
        label: CatchSkeleton.sampleDateText,
        rows: [
          for (var index = 0; index < 4; index += 1)
            NotificationRowDisplay(
              id: 'sample-$index',
              type: ActivityNotificationType.eventReminder,
              title: CatchSkeleton.sampleRecordTitle,
              subtitle: CatchSkeleton.sampleDescriptionText,
              createdAt: DateTime(2026),
              timeLabel: '00',
              isUnread: false,
            ),
        ],
      ),
    ],
    unread: const [],
  );

  final List<NotificationDayGroup> groups;

  /// What Mark all read marks; without any the page has no such button.
  final List<ActivityNotification> unread;
}

final class NotificationDayGroup {
  const NotificationDayGroup({required this.label, required this.rows});

  final String label;
  final List<NotificationRowDisplay> rows;
}

final class NotificationRowDisplay {
  const NotificationRowDisplay({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.createdAt,
    required this.timeLabel,
    required this.isUnread,
    this.route,
  });

  final String id;
  final ActivityNotificationType type;
  final String title;
  final String subtitle;
  final DateTime createdAt;
  final String timeLabel;
  final bool isUnread;
  final String? route;
}

List<NotificationRowDisplay> notificationRowsFromNotifications(
  Iterable<ActivityNotification> notifications, {
  required DateTime now,
  required AppLocalizations l10n,
  required String? Function(ActivityNotification notification) routeFor,
  bool markingAllRead = false,
}) {
  return notifications
      .where((notification) => notification.isVisibleInActivity)
      .map(
        (notification) => NotificationRowDisplay(
          id: notification.id,
          type: notification.type,
          title: notification.title,
          subtitle: notification.body,
          createdAt: notification.createdAt,
          route: routeFor(notification),
          timeLabel: relativeNotificationTime(
            notification.createdAt,
            now,
            l10n,
          ),
          isUnread: notification.isUnread && !markingAllRead,
        ),
      )
      .toList(growable: false)
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

List<NotificationDayGroup> groupNotificationRows(
  List<NotificationRowDisplay> rows, {
  required DateTime now,
  required AppLocalizations l10n,
}) {
  final today = <NotificationRowDisplay>[];
  final yesterday = <NotificationRowDisplay>[];
  final thisWeek = <NotificationRowDisplay>[];
  final earlier = <NotificationRowDisplay>[];
  final weekAgo = now.subtract(const Duration(days: 7));

  for (final row in rows) {
    if (DateUtils.isSameDay(row.createdAt, now)) {
      today.add(row);
    } else if (DateUtils.isSameDay(
      row.createdAt,
      now.subtract(const Duration(days: 1)),
    )) {
      yesterday.add(row);
    } else if (row.createdAt.isAfter(weekAgo)) {
      thisWeek.add(row);
    } else {
      earlier.add(row);
    }
  }

  return [
    if (today.isNotEmpty)
      NotificationDayGroup(
        label: l10n.dashboardNotificationsListStateLabelToday,
        rows: today,
      ),
    if (yesterday.isNotEmpty)
      NotificationDayGroup(
        label: l10n.dashboardNotificationsListStateLabelYesterday,
        rows: yesterday,
      ),
    if (thisWeek.isNotEmpty)
      NotificationDayGroup(
        label: l10n.dashboardNotificationsListStateLabelThisWeek,
        rows: thisWeek,
      ),
    if (earlier.isNotEmpty)
      NotificationDayGroup(
        label: l10n.dashboardNotificationsListStateLabelEarlier,
        rows: earlier,
      ),
  ];
}

String relativeNotificationTime(
  DateTime time,
  DateTime now,
  AppLocalizations l10n,
) {
  final difference = now.difference(time);
  if (difference.inMinutes < 1) {
    return l10n.dashboardNotificationsListStateVisiblecopyNow;
  }
  if (difference.inMinutes < 60) {
    return l10n.dashboardNotificationsListStateVisiblecopyInminutesM(
      inMinutes: difference.inMinutes,
    );
  }
  if (difference.inHours < 24) {
    return l10n.dashboardNotificationsListStateVisiblecopyInhoursH(
      inHours: difference.inHours,
    );
  }
  // After a week a date says more than a count of days.
  if (difference.inDays >= 7) {
    return AppTimeFormatters.pastDate(time, now: now);
  }
  return l10n.dashboardNotificationsListStateVisiblecopyIndaysD(
    inDays: difference.inDays,
  );
}
