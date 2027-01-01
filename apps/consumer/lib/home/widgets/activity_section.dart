import 'package:catch_consumer_app/home/notifications_list_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Activity for a guest who is not signed in.
class ActivitySignedOutEmptyState extends StatelessWidget {
  const ActivitySignedOutEmptyState({super.key, required this.onSignIn});

  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return CatchEmptyState(
      icon: CatchIcons.notifications,
      title: context.l10n.dashboardActivitySectionTitleNoActivityYet,
      message: context.l10n.dashboardActivitySectionMessageSignInAndBook,
      actions: [
        CatchButton(
          label: context.l10n.sharedActionSignIn,
          onPressed: onSignIn,
        ),
      ],
    );
  }
}

/// The Activity list in whatever state it is in: rows grouped by day,
/// the empty state, the loading rows or the error with a retry.
class ActivitySection extends StatelessWidget {
  const ActivitySection.fromState({
    super.key,
    required this.state,
    this.showEmptyState = true,
    this.onRetry,
    this.onOpen,
    this.failedId,
  });

  final NotificationsListState state;
  final bool showEmptyState;
  final VoidCallback? onRetry;
  final ValueChanged<NotificationRowDisplay>? onOpen;

  /// The notification whose page did not open; said over its row.
  final String? failedId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (state) {
      NotificationsActivityLoading() ||
      NotificationsAccessLoading() => const ActivitySectionSkeleton(count: 2),
      NotificationsAccessError(:final error) => CatchLocalizedErrorState(
        error,
        title: l10n.dashboardActivitySectionTitleActivityUnavailable,
        context: AppErrorContext.auth,
        onRetry: onRetry,
      ),
      NotificationsActivityError(:final error?) => CatchLocalizedErrorState(
        error,
        title: l10n.dashboardActivitySectionTitleActivityUnavailable,
        context: AppErrorContext.dashboard,
        onRetry: onRetry,
      ),
      NotificationsActivityError() => CatchErrorState(
        retryLabel: l10n.sharedActionTryAgain,
        title: l10n.dashboardActivitySectionTitleActivityUnavailable,
        message: l10n.dashboardActivitySectionMessageCouldNotLoadActivity,
        onRetry: onRetry,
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
        onOpen: onOpen,
        failedId: failedId,
      ),
    };
  }
}

/// The rows under their day: Today, Yesterday, This week, Earlier.
class NotificationDayList extends StatelessWidget {
  const NotificationDayList({
    super.key,
    required this.groups,
    this.onOpen,
    this.failedId,
  });

  final List<NotificationDayGroup> groups;
  final ValueChanged<NotificationRowDisplay>? onOpen;

  /// The notification whose page did not open; said over its row.
  final String? failedId;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        for (final group in groups)
          CatchSection(
            title: group.label,
            children: [
              for (final row in group.rows) ...[
                if (row.id == failedId)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: context
                        .l10n
                        .dashboardNotificationRouteUtilVisiblecopyCouldNotOpenThis,
                  ),
                NotificationRow(
                  type: row.type,
                  title: row.title,
                  time: row.timeLabel,
                  body: row.subtitle,
                  unread: row.isUnread,
                  onTap: row.route == null || open == null
                      ? null
                      : () => open(row),
                ),
              ],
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
      emphasis: unread
          ? CatchIndexRowEmphasis.unread
          : CatchIndexRowEmphasis.regular,
      onTap: onTap,
      end: CatchRowEnd.value(time.isEmpty ? null : time),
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
  ActivityNotificationType.eventReminder => (
    CatchIcons.event,
    CatchIndexRowTone.neutral,
  ),
  ActivityNotificationType.organizerUpdate => (
    CatchIcons.organizer,
    CatchIndexRowTone.neutral,
  ),
  // Never listed (see ActivityNotification.isVisibleInActivity).
  ActivityNotificationType.formResponse || ActivityNotificationType.unknown => (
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
