import 'package:flutter/foundation.dart';

enum HostCustomerFilter {
  all,
  newToOrganizer,
  attended,
  firstTime,
  repeat,
  regular,
  atRisk,
  reliable,
  needsConfirmation,
  advocate,
  highImpactAdvocate,
  whatsappReachable,
  smsReachable,
  activeMember,
  lapsedMember,
  memberNoRecentAttendance,
  frequentNonMember,
}

/// @feature people-tags-and-segments
@immutable
class HostCustomerManualTag {
  const HostCustomerManualTag({required this.tagId, required this.label});

  final String tagId;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is HostCustomerManualTag &&
      other.tagId == tagId &&
      other.label == label;

  @override
  int get hashCode => Object.hash(tagId, label);
}
