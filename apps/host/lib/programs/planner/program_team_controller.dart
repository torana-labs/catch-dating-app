import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_team_controller.g.dart';

/// The team: the program, the live `programStaffViews` rows and the pending
/// invites. It waits for both lists, so nobody looks uninvited while theirs is
/// loading. Invites that fail don't hide the team; the page says so instead.
@riverpod
HostProgramReport<HostProgramTeam> hostProgramTeamController(
  Ref ref,
  String programId,
) {
  final staff = catchAsyncStateFromAsyncValue(
    ref.watch(programStaffStreamProvider(programId)),
  );
  final invites = catchAsyncStateFromAsyncValue(
    ref.watch(programStaffInvitesProvider(programId)),
  );
  return HostProgramReport(
    program: ref.watch(hostProgramControllerProvider(programId)),
    value: switch (staff.value) {
      final staff? when invites.hasData || invites.error != null => (
        staff: staff,
        invites: invites.value,
      ),
      _ => null,
    },
    error: staff.error,
  );
}

/// The reads a team refresh invalidates, after a failed load. A write needs
/// no refresh: both lists are listeners and show the change themselves.
List<ProviderOrFamily> hostProgramTeamReads(String programId) => [
  ...hostProgramReads(programId),
  programStaffStreamProvider(programId),
  programStaffInvitesProvider(programId),
];
