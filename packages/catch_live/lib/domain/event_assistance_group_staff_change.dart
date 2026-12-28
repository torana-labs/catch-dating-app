import 'package:catch_live/domain/event_assistance_group_staff.dart';

sealed class AssistanceGroupStaffDecision {
  const AssistanceGroupStaffDecision();
}

final class AssistanceAssignGroupDuty extends AssistanceGroupStaffDecision {
  const AssistanceAssignGroupDuty({
    required this.duty,
    required this.expiresAt,
  });
  final AssistanceGroupDuty duty;
  final int expiresAt;
}

final class AssistanceRemoveGroupDuty extends AssistanceGroupStaffDecision {
  const AssistanceRemoveGroupDuty();
}

/// Whose duty changes: someone new by phone, or someone already on the staff.
sealed class EventGroupStaffPerson {
  const EventGroupStaffPerson();
}

final class EventGroupStaffByPhone extends EventGroupStaffPerson {
  const EventGroupStaffByPhone(this.phoneNumber);
  final String phoneNumber;
}

final class EventGroupStaffKnown extends EventGroupStaffPerson {
  const EventGroupStaffKnown(this.uid);
  final String uid;
}
