import 'package:catch_dating_app/contexts/messaging/data/activity_notification_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/activity_notification.dart';
import 'package:catch_dating_app/dashboard/presentation/notification_route_util.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_state.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Activity for a guest who is not signed in.
class ActivitySignedOutEmptyState extends StatelessWidget {
  const ActivitySignedOutEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return CatchEmptyState(
      icon: CatchIcons.notifications,
      title: context.l10n.dashboardActivitySectionTitleNoActivityYet,
      message: context.l10n.dashboardActivitySectionMessageSignInAndBook,
    );
  }
}

/// The Activity list in whatever state it is in: rows grouped by day,
/// the empty state, the loading rows or the error with a retry.
class ActivitySection extends ConsumerWidget {
  const ActivitySection({
    super.key,
    required this.uid,
    this.state,
    this.showEmptyState = true,
    this.onRetry,
    this.onOpenRoute,
  });

  const ActivitySection.fromState({
    super.key,
    required this.state,
    this.showEmptyState = true,
    this.onRetry,
    this.onOpenRoute,
  }) : uid = null;

  final String? uid;
  final NotificationsListState? state;
  final bool showEmptyState;
  final VoidCallback? onRetry;
  final ValueChanged<String>? onOpenRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final uid = this.uid;
    final sectionState =
        state ??
        buildNotificationsListState(
          l10n: l10n,
          uid: AsyncData(uid!),
          notifications: ref.watch(watchActivityNotificationsProvider(uid)),
          now: DateTime.now(),
        );
    final retry =
        onRetry ??
        (uid == null
            ? null
            : () => ref.invalidate(watchActivityNotificationsProvider(uid)));

    return switch (sectionState) {
      NotificationsActivityLoading() ||
      NotificationsAccessLoading() => const ActivitySectionSkeleton(count: 2),
      NotificationsAccessError(:final error) => CatchLocalizedErrorState(
        error,
        context: AppErrorContext.auth,
        mode: CatchErrorStateMode.compact,
        onRetry: onRetry,
      ),
      NotificationsActivityError(:final error?) => CatchLocalizedErrorState(
        error,
        context: AppErrorContext.dashboard,
        mode: CatchErrorStateMode.compact,
        onRetry: retry,
      ),
      NotificationsActivityError() => CatchErrorState(
        retryLabel: l10n.sharedActionTryAgain,
        title: l10n.dashboardActivitySectionTitleActivityUnavailable,
        message: l10n.dashboardActivitySectionMessageCouldNotLoadActivity,
        mode: CatchErrorStateMode.compact,
        onRetry: retry,
      ),
      NotificationsEmpty() || NotificationsSignedOut() =>
        showEmptyState
            ? CatchEmptyState(
                icon: CatchIcons.notifications,
                title: l10n.dashboardActivitySectionTitleNoNewActivity,
                message:
                    l10n.dashboardActivitySectionMessageNewCatchesBookingsAnd,
              )
            : const SizedBox.shrink(),
      NotificationsContent(:final groups) => NotificationDayList(
        groups: groups,
        onOpenRoute: onOpenRoute,
      ),
    };
  }
}

/// The rows under their day: Today, Yesterday, This week, Earlier.
class NotificationDayList extends StatelessWidget {
  const NotificationDayList({
    super.key,
    required this.groups,
    this.onOpenRoute,
  });

  final List<NotificationDayGroup> groups;
  final ValueChanged<String>? onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final open =
        onOpenRoute ?? (route) => openNotificationRoute(context, route);
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        for (final group in groups)
          CatchSection(
            title: group.label,
            children: [
              for (final row in group.rows)
                NotificationRow(
                  type: row.type,
                  title: row.title,
                  time: row.timeLabel,
                  body: row.subtitle,
                  unread: row.isUnread,
                  onTap: switch (row.route) {
                    final route? => () => open(route),
                    null => null,
                  },
                ),
            ],
          ),
      ],
    );
  }
}

/// Activity's loading shape: a day's rows, from the real components.
class ActivitySectionSkeleton extends StatelessWidget {
  const ActivitySectionSkeleton({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchSection(
        title: l10n.dashboardNotificationsListStateLabelToday,
        children: [
          for (var index = 0; index < count; index += 1)
            NotificationRow(
              title: l10n.dashboardActivitySectionTitleNoNewActivity,
              body: l10n.dashboardActivitySectionMessageNewCatchesBookingsAnd,
              time: l10n.dashboardNotificationsListStateVisiblecopyNow,
            ),
        ],
      ),
    );
  }
}

/// One Activity row: the kind's icon in its tone, the title, the body
/// and how long ago. Unread rows read bold with a dot.
class NotificationRow extends StatelessWidget {
  const NotificationRow({
    super.key,
    this.type = ActivityNotificationType.eventReminder,
    this.title = '',
    this.time = '',
    this.body = '',
    this.unread = false,
    this.onTap,
  });

  final ActivityNotificationType type;
  final String title;
  final String time;
  final String body;
  final bool unread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = notificationRowVisual(type);
    final time = this.time.trim();
    final body = this.body.trim();
    return CatchIndexRow(
      icon: icon,
      iconTone: tone,
      title: title,
      titleMaxLines: 2,
      body: body.isEmpty ? null : body,
      value: time.isEmpty ? null : time,
      emphasis: unread
          ? CatchIndexRowEmphasis.unread
          : CatchIndexRowEmphasis.regular,
      onTap: onTap,
    );
  }
}

/// The icon and tone each kind of notification takes.
(IconData, CatchIndexRowTone) notificationRowVisual(
  ActivityNotificationType type,
) => switch (type) {
  ActivityNotificationType.match ||
  ActivityNotificationType.crossPathsInvitation ||
  ActivityNotificationType.crossPathsInvitationAccepted => (
    CatchIcons.people,
    CatchIndexRowTone.success,
  ),
  ActivityNotificationType.crossPathsInvitationDeclined => (
    CatchIcons.people,
    CatchIndexRowTone.neutral,
  ),
  ActivityNotificationType.message => (CatchIcons.chat, CatchIndexRowTone.info),
  ActivityNotificationType.eventReminder ||
  ActivityNotificationType.organizerUpdate => (
    CatchIcons.notifications,
    CatchIndexRowTone.neutral,
  ),
  ActivityNotificationType.eventSignup => (
    CatchIcons.success,
    CatchIndexRowTone.success,
  ),
  ActivityNotificationType.waitlistPromotion ||
  ActivityNotificationType.waitlistOffer ||
  ActivityNotificationType.waitlistOfferExpiring => (
    CatchIcons.pending,
    CatchIndexRowTone.warning,
  ),
  ActivityNotificationType.waitlistOfferExpired => (
    CatchIcons.eventUnavailable,
    CatchIndexRowTone.neutral,
  ),
  ActivityNotificationType.eventCancelled ||
  ActivityNotificationType.crossPathsPlanCancelled => (
    CatchIcons.close,
    CatchIndexRowTone.danger,
  ),
  ActivityNotificationType.eventUpdated => (
    CatchIcons.refresh,
    CatchIndexRowTone.neutral,
  ),
};
