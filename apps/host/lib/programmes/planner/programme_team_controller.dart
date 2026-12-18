import 'package:catch_dating_app/contexts/programmes/data/program_staff_views_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programmes/planner/programme_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_reports_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'programme_team_controller.g.dart';

/// The team: the programme and the live `programStaffViews` rows.
@riverpod
HostProgrammeReport<ProgramStaffList> hostProgrammeTeamController(
  Ref ref,
  String programId,
) {
  final staff = ref.watch(programStaffStreamProvider(programId));
  return HostProgrammeReport(
    programme: ref.watch(hostProgrammeControllerProvider(programId)),
    value: staff.value,
    error: staff.error,
  );
}

/// The reads a team refresh invalidates, after a failed load. A write needs
/// no refresh: the staff list is a listener and shows the grant or revoke
/// itself.
List<ProviderOrFamily> hostProgrammeTeamReads(String programId) => [
  ...hostProgrammeReads(programId),
  programStaffStreamProvider(programId),
];
