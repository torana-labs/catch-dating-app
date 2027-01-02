import 'package:catch_messaging/domain/activity_notification.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    if (onTap == null) {
      return CatchFactRow(
        icon: icon,
        label: title,
        value: time.isEmpty ? null : time,
        support: body.isEmpty ? null : body,
      );
    }
    return CatchLinkRow(
      icon: icon,
      iconTone: tone,
      title: title,
      support: body.isEmpty ? null : body,
      emphasis: unread
          ? CatchIndexRowEmphasis.unread
          : CatchIndexRowEmphasis.regular,
      value: time.isEmpty ? null : time,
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
