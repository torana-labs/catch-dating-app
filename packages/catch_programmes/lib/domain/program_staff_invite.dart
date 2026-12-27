import 'package:catch_programmes/domain/program_models.dart';

/// A staff invite nobody has used yet: who it is for, the job, and the
/// program it opens.
///
/// It is bound to [phone]. The account signed in with that number joins with
/// it; the program's administrators see it until then and can cancel it.
class ProgramStaffInvite {
  const ProgramStaffInvite({
    required this.id,
    required this.programId,
    required this.programTitle,
    required this.organizerName,
    required this.phone,
    required this.name,
    required this.duties,
    required this.expiresAt,
  });

  factory ProgramStaffInvite.fromMap(
    String id,
    Map<Object?, Object?> map, {
    required DateTime expiresAt,
  }) => ProgramStaffInvite(
    id: id,
    programId: requiredString(map, 'programId'),
    programTitle: map['programTitle'] as String?,
    organizerName: map['organizerName'] as String?,
    phone: map['phoneE164'] as String? ?? '',
    name: map['displayName'] as String? ?? '',
    duties: [
      for (final duty in mapList(map['duties'], 'duties'))
        ProgramDutyAssignment.fromMap(duty).duty,
    ],
    expiresAt: expiresAt,
  );

  final String id;
  final String programId;

  /// Null on invites sent before they carried the names.
  final String? programTitle;
  final String? organizerName;
  final String phone;

  /// The name the inviter typed.
  final String name;
  final List<ProgramStaffDuty> duties;
  final DateTime expiresAt;
}

/// The [invites] that still work at [now], the first to run out first.
List<ProgramStaffInvite> liveProgramStaffInvites(
  List<ProgramStaffInvite> invites,
  DateTime now,
) => [
  for (final invite in invites)
    if (invite.expiresAt.isAfter(now)) invite,
]..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
