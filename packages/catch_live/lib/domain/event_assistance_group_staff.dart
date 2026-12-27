import 'package:catch_live/domain/event_assistance_parsing.dart';

enum AssistanceGroupDuty { lead, pacer, sweep }

enum AssistanceGroupPermission {
  readProgress,
  confirmDeparture,
  transferGroup,
  recordCheckpoint,
  resolveAccountability,
}

extension AssistanceGroupDutyPermissions on AssistanceGroupDuty {
  Set<AssistanceGroupPermission> get permissions => switch (this) {
    AssistanceGroupDuty.lead || AssistanceGroupDuty.pacer => Set.unmodifiable(
      AssistanceGroupPermission.values,
    ),
    AssistanceGroupDuty.sweep => const {
      AssistanceGroupPermission.readProgress,
      AssistanceGroupPermission.recordCheckpoint,
      AssistanceGroupPermission.resolveAccountability,
    },
  };
}

final class AssistanceGroupStaffDuty {
  const AssistanceGroupStaffDuty._({
    required this.duty,
    required this.expiresAt,
    required this.sourceHash,
    required this.grantedBy,
    required this.grantedAt,
  });
  final AssistanceGroupDuty duty;
  final int expiresAt, grantedAt;
  final String sourceHash, grantedBy;

  factory AssistanceGroupStaffDuty.fromJson(
    Object? raw, {
    required String groupId,
    required int serverTime,
  }) {
    final map = assistanceObject(raw, {
      'groupId',
      'duty',
      'expiresAtMillis',
      'sourceHash',
      'grantedBy',
      'grantedAtMillis',
    });
    final expiry = assistanceInteger(map['expiresAtMillis']);
    final granted = assistanceInteger(map['grantedAtMillis']);
    if (map['groupId'] != groupId ||
        granted > serverTime ||
        expiry <= granted) {
      throw const FormatException('Invalid group staff duty evidence.');
    }
    return AssistanceGroupStaffDuty._(
      duty: assistanceEnum(AssistanceGroupDuty.values, map['duty']),
      expiresAt: expiry,
      grantedAt: granted,
      sourceHash: assistanceHash(map['sourceHash']),
      grantedBy: assistanceText(map['grantedBy'], 180),
    );
  }
}

/// One person's duty for one group, from their staff grant. A revoked grant
/// has none; one past [expiresAt] has ended.
final class EventGroupStaffDuty {
  const EventGroupStaffDuty({
    required this.uid,
    required this.displayName,
    required this.groupId,
    required this.duty,
    required this.expiresAt,
  });

  static List<EventGroupStaffDuty> fromGrant(Map<String, Object?> grant) {
    final duties = grant['groupDuties'];
    if (grant['status'] != 'active' || duties is! List<Object?>) {
      return const [];
    }
    return [
      for (final raw in duties)
        if (assistanceObject(raw) case final duty)
          EventGroupStaffDuty(
            uid: assistanceText(grant['uid'], 180),
            displayName: assistanceText(grant['displayName']),
            groupId: assistanceId(duty['groupId']),
            duty: assistanceEnum(AssistanceGroupDuty.values, duty['duty']),
            expiresAt: assistanceInteger(duty['expiresAtMillis']),
          ),
    ];
  }

  final String uid, displayName, groupId;
  final AssistanceGroupDuty duty;
  final int expiresAt;
}

/// The duties the server accepts for a group: only a pace group has pacers.
List<AssistanceGroupDuty> assistanceGroupDutiesFor({required bool paceGroup}) =>
    [
      for (final duty in AssistanceGroupDuty.values)
        if (paceGroup || duty != AssistanceGroupDuty.pacer) duty,
    ];

/// When a duty can be given and when it ends: an hour after the event, for
/// the closing sweep. The server lets a duty end at most 14 days ahead.
final class AssistanceGroupDutyWindow {
  const AssistanceGroupDutyWindow(this._eventEnd);
  final DateTime _eventEnd;

  DateTime get endsAt => _eventEnd.add(const Duration(hours: 1));
  DateTime get opensAt => endsAt.subtract(const Duration(days: 14));
  bool closedAt(DateTime now) => !endsAt.isAfter(now);
}
