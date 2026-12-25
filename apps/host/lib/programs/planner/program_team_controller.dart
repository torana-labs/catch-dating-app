import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_staff_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_team_controller.g.dart';

/// The team: the program and the live `programStaffViews` rows.
@riverpod
HostProgramReport<ProgramStaffList> hostProgramTeamController(
  Ref ref,
  String programId,
) {
  final staff = catchAsyncStateFromAsyncValue(
    ref.watch(programStaffStreamProvider(programId)),
  );
  return HostProgramReport(
    program: ref.watch(hostProgramControllerProvider(programId)),
    value: staff.value,
    error: staff.error,
  );
}

/// The reads a team refresh invalidates, after a failed load. A write needs
/// no refresh: the staff list is a listener and shows the grant or revoke
/// itself.
List<ProviderOrFamily> hostProgramTeamReads(String programId) => [
  ...hostProgramReads(programId),
  programStaffStreamProvider(programId),
];
