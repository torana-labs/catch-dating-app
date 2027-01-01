import 'package:catch_consumer_app/home/activity_screen.dart';
import 'package:catch_consumer_app/home/notifications_list_state.dart';
import 'package:catch_consumer_app/home/widgets/notification_row.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_test_support/design_fixtures/dashboard_surface_fixtures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Row states',
  type: NotificationRow,
  path: '[P1 product surfaces]/Dashboard activity',
)
Widget dashboardNotificationRowReviewStates(BuildContext context) {
  final rows = _notificationDayGroups().first.rows;
  return WidgetbookPageCatalogFrame(
    title: 'NotificationRow',
    contractId: 'dashboard.activity.notification_row',
    children: [
      WidgetbookPageStateCard(
        label: 'mixed read state',
        child: WidgetbookDashboardPrimitiveFrame(
          child: Column(
            children: [
              for (final row in rows)
                NotificationRow(
                  type: row.type,
                  title: row.title,
                  time: row.timeLabel,
                  body: row.subtitle,
                  unread: row.isUnread,
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

List<NotificationDayGroup> _notificationDayGroups() {
  return [
    NotificationDayGroup(
      label: 'Today',
      rows: [
        NotificationRowDisplay(
          id: 'notification-0',
          type: ActivityNotificationType.eventReminder,
          title: 'Event starts tomorrow',
          subtitle: 'Sea Face Social meets at Carter Road Jetty.',
          createdAt: DashboardSurfaceFixtures.now,
          timeLabel: '2h',
          isUnread: true,
        ),
        NotificationRowDisplay(
          id: 'notification-1',
          type: ActivityNotificationType.match,
          title: 'You picked each other',
          subtitle: 'You and Riya picked each other after Sunday socials.',
          createdAt: DashboardSurfaceFixtures.now.subtract(
            const Duration(hours: 6),
          ),
          timeLabel: '6h',
          isUnread: false,
        ),
      ],
    ),
    NotificationDayGroup(
      label: 'Earlier',
      rows: [
        NotificationRowDisplay(
          id: 'notification-2',
          type: ActivityNotificationType.organizerUpdate,
          title: 'New club update',
          subtitle: 'Sea Face Social added a monsoon breakfast run.',
          createdAt: DashboardSurfaceFixtures.now.subtract(
            const Duration(days: 1),
          ),
          timeLabel: '1d',
          isUnread: false,
        ),
      ],
    ),
  ];
}
