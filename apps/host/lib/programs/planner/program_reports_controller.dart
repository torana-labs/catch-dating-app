import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_reports_controller.g.dart';

/// Attendance: the program (for names) and `getProgramAttendanceReport`.
@riverpod
HostProgramReport<ProgramAttendanceReport> hostProgramAttendanceController(
  Ref ref,
  String programId,
) {
  final report = catchAsyncStateFromAsyncValue(
    ref.watch(programAttendanceReportProvider(programId)),
  );
  return HostProgramReport(
    program: ref.watch(hostProgramControllerProvider(programId)),
    value: report.value,
    error: report.error,
  );
}

/// The trip ledger: the program and the live trips.
@riverpod
HostProgramReport<ProgramTripList> hostProgramTripsController(
  Ref ref,
  String programId,
) {
  final trips = catchAsyncStateFromAsyncValue(
    ref.watch(programTripsStreamProvider(programId)),
  );
  return HostProgramReport(
    program: ref.watch(hostProgramControllerProvider(programId)),
    value: trips.value,
    error: trips.error,
  );
}

/// The counts-only share view: the work access (title, dates and
/// function names, which a family viewer may read) and
/// `getProgramStakeholderCounts`.
@riverpod
HostProgramShareState hostProgramShareController(Ref ref, String programId) {
  final access = catchAsyncStateFromAsyncValue(
    ref.watch(programWorkEntryProvider(programId, null)),
  );
  final counts = catchAsyncStateFromAsyncValue(
    ref.watch(programStakeholderCountsProvider(programId)),
  );
  return HostProgramShareState(
    access: access.value?.value,
    counts: counts.value,
    error: counts.error ?? access.error,
  );
}

/// The reads an attendance refresh invalidates: the program and its
/// attendance report.
List<ProviderOrFamily> hostProgramAttendanceReads(String programId) => [
  ...hostProgramReads(programId),
  programAttendanceReportProvider(programId),
];

/// The reads a trip-ledger refresh invalidates: the program and its trips.
List<ProviderOrFamily> hostProgramTripsReads(String programId) => [
  ...hostProgramReads(programId),
  programTripsStreamProvider(programId),
];

/// [hostProgramTripsReads] read again through a container captured before an
/// `await`.
void refreshHostProgramTripsIn(ProviderContainer container, String programId) =>
    hostProgramTripsReads(programId).forEach(container.invalidate);

/// The reads a share refresh invalidates: the work entry and the
/// stakeholder counts.
List<ProviderOrFamily> hostProgramShareReads(String programId) => [
  programWorkEntryProvider(programId, null),
  programStakeholderCountsProvider(programId),
];
