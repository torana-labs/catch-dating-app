import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity_notification.freezed.dart';
part 'activity_notification.g.dart';

enum ActivityNotificationType {
  message,
  match,
  eventReminder,
  eventSignup,
  waitlistPromotion,
  waitlistOffer,
  waitlistOfferExpiring,
  waitlistOfferExpired,
  eventCancelled,
  eventUpdated,
  organizerUpdate,

  /// What is on in the guest's city this week, for those who asked for it.
  weeklyRoundup,
  crossPathsInvitation,
  crossPathsInvitationAccepted,
  crossPathsInvitationDeclined,
  crossPathsPlanCancelled,

  /// An organizer form automation fired. Sent to the organizer's managers;
  /// it belongs to Host, so a guest's Activity leaves it out.
  formResponse,

  /// A type this build does not know: a newer backend wrote it. Decoding
  /// maps it here instead of failing the whole list, and Activity skips it.
  unknown,
}

@freezed
abstract class ActivityNotification with _$ActivityNotification {
  const ActivityNotification._();

  const factory ActivityNotification({
    @JsonKey(includeToJson: false) required String id,
    required String uid,
    @JsonKey(unknownEnumValue: ActivityNotificationType.unknown)
    required ActivityNotificationType type,
    required String title,
    required String body,
    @TimestampConverter() required DateTime createdAt,
    @NullableTimestampConverter() DateTime? readAt,
    String? matchId,
    String? eventId,
    String? organizerId,
    String? postId,
    String? invitationId,
    String? actorUid,
    String? actorName,
  }) = _ActivityNotification;

  factory ActivityNotification.fromJson(Map<String, dynamic> json) =>
      _$ActivityNotificationFromJson(json);

  bool get isUnread => readAt == null;

  /// Whether a guest's Activity lists it: chat messages have their own inbox,
  /// form automations belong to Host, and an unknown type has no row to draw.
  bool get isVisibleInActivity => switch (type) {
    ActivityNotificationType.message ||
    ActivityNotificationType.formResponse ||
    ActivityNotificationType.unknown => false,
    _ => true,
  };
}
