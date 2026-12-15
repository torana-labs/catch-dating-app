import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/messaging/data/activity_notification_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/activity_notification.dart';
import 'package:catch_dating_app/dashboard/presentation/activity_screen.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_view_model.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/activity_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/design_fixtures/utility_surface_fixtures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/contract_preview.dart';
import '../support/page_preview.dart';
import '../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';

final _notifications = UtilitySurfaceFixtures.notifications;

@widgetbook.UseCase(
  name: 'Screen states',
  type: ActivityScreen,
  path: '[P3 utility surfaces]/Notifications',
)
Widget activityScreenStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ActivityScreen',
    contractId: 'screen.notifications.list',
    children: [
      WidgetbookPageStateCard(
        label: 'uid loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _ActivityScreenScope(
            uidStream: widgetbookUtilityLoadingStream<String?>(),
            notificationsStream: Stream.value(_notifications),
            child: const ActivityScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'uid error',
        child: WidgetbookUtilityDeviceFrame(
          child: _ActivityScreenScope(
            uidStream: widgetbookUtilityErrorStream<String?>('Identity failed'),
            notificationsStream: Stream.value(_notifications),
            child: const ActivityScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'signed out',
        child: WidgetbookUtilityDeviceFrame(
          child: _ActivityScreenScope(
            uidStream: Stream<String?>.value(null),
            notificationsStream: Stream.value(_notifications),
            child: const ActivityScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'mark-all-read visible',
        child: WidgetbookUtilityDeviceFrame(
          child: _ActivityScreenScope(
            notificationsStream: Stream.value(_notifications),
            child: const ActivityScreen(),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'activity error',
        child: WidgetbookUtilityDeviceFrame(
          child: _ActivityScreenScope(
            notificationsStream: widgetbookUtilityErrorStream(
              'Activity stream failed',
            ),
            child: const ActivityScreen(),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Section states',
  type: ActivitySection,
  path: '[P3 utility surfaces]/Notifications',
)
Widget activitySectionStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ActivitySection',
    contractId: 'screen.notifications.list.activity_body',
    children: [
      for (final (label, notifications) in [
        ('loading', const AsyncLoading<List<ActivityNotification>>()),
        ('empty', const AsyncData(<ActivityNotification>[])),
        (
          'error',
          AsyncError<List<ActivityNotification>>(
            StateError('Activity unavailable'),
            StackTrace.empty,
          ),
        ),
        ('grouped read and unread', AsyncData(_notifications)),
      ])
        WidgetbookPageStateCard(
          label: label,
          child: Builder(
            builder: (context) => ActivitySection.fromState(
              state: buildNotificationsListState(
                l10n: context.l10n,
                uid: const AsyncData<String?>(widgetbookUtilityViewerUid),
                notifications: notifications,
                now: DateTime.now(),
              ),
              onRetry: widgetbookNoop,
              onOpenRoute: _ignoreRoute,
            ),
          ),
        ),
    ],
  );
}

void _ignoreRoute(String _) {}

Widget notificationRowStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'NotificationRow',
    contractId: 'screen.notifications.list.row',
    children: [
      WidgetbookPageStateCard(
        label: 'unread event reminder',
        child: const NotificationRow(
          type: ActivityNotificationType.eventReminder,
          title: 'Event starts tomorrow',
          time: '2h',
          body: 'Sundowner 5K meets at the harbour steps.',
          unread: true,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'read signup',
        child: const NotificationRow(
          type: ActivityNotificationType.eventSignup,
          title: 'You are booked',
          time: '5h',
          body: 'Your spot is confirmed for Wednesday evening.',
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'long copy',
        child: const NotificationRow(
          type: ActivityNotificationType.organizerUpdate,
          title:
              'Lantern Lane Social added a new slower return-to-running loop',
          time: 'yesterday',
          body:
              'The host posted pacing notes, regroup points, and cafe timing for members returning after a break.',
          unread: true,
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookPageStateCard(
        label: 'non-navigable cancellation',
        child: const NotificationRow(
          type: ActivityNotificationType.eventCancelled,
          title: 'Morning run was cancelled',
          time: 'mon',
          body: 'Heavy rain moved the session to next week.',
        ),
      ),
    ],
  );
}

class _ActivityScreenScope extends StatelessWidget {
  const _ActivityScreenScope({
    required this.child,
    required this.notificationsStream,
    this.uidStream,
  });

  final Widget child;
  final Stream<String?>? uidStream;
  final Stream<List<ActivityNotification>> notificationsStream;

  @override
  Widget build(BuildContext context) {
    return WidgetbookFixtureScope(
      overrides: [
        uidProvider.overrideWith(
          (ref) =>
              uidStream ?? Stream<String?>.value(widgetbookUtilityViewerUid),
        ),
        watchActivityNotificationsProvider(
          widgetbookUtilityViewerUid,
        ).overrideWith((ref) => notificationsStream),
      ],
      child: child,
    );
  }
}
