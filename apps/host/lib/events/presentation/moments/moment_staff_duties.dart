import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_models.dart';

/// The duties staff can hold in one scope, by their stored names. Event staff
/// hold one of two roles, which the server reads as these duties.
class MomentStaffDuties {
  MomentStaffDuties(OrganizerMomentScopeKind scope)
    : forProgram = scope == OrganizerMomentScopeKind.program;

  final bool forProgram;

  late final List<String> names = forProgram
      ? [for (final duty in ProgramStaffDuty.values) duty.name]
      : [HostWorkDuty.functionCheckIn.name, HostWorkDuty.eventLead.name];

  /// A stored duty nobody can hold reached nobody, so it is picked again.
  String? known(String? duty) => names.contains(duty) ? duty : null;

  String label(AppLocalizations l, String duty) => forProgram
      ? programDutyLabel(l, ProgramStaffDuty.values.byName(duty))
      : duty == HostWorkDuty.eventLead.name
      ? l.hostStaffDutyEventLead
      : l.hostStaffDutyDoor;
}
