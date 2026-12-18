import 'package:catch_dating_app/contexts/programmes/data/program_transport_views_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_work_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programmes/planner/programme_controller.dart';
import 'package:catch_host_app/programmes/planner/programme_reports_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'programme_reports_controller.g.dart';

/// Attendance: the programme (for names) and `getProgramAttendanceReport`.
@riverpod
HostProgrammeReport<ProgramAttendanceReport> hostProgrammeAttendanceController(
  Ref ref,
  String programId,
) {
  final report = ref.watch(programAttendanceReportProvider(programId));
  return HostProgrammeReport(
    programme: ref.watch(hostProgrammeControllerProvider(programId)),
    value: report.value,
    error: report.error,
  );
}

/// The trip ledger: the programme and the live trips.
@riverpod
HostProgrammeReport<ProgramTripList> hostProgrammeTripsController(
  Ref ref,
  String programId,
) {
  final trips = ref.watch(programTripsStreamProvider(programId));
  return HostProgrammeReport(
    programme: ref.watch(hostProgrammeControllerProvider(programId)),
    value: trips.value,
    error: trips.error,
  );
}

/// The counts-only share view: the work access (title, dates and
/// function names, which a family viewer may read) and
/// `getProgramStakeholderCounts`.
@riverpod
HostProgrammeShareState hostProgrammeShareController(
  Ref ref,
  String programId,
) {
  final access = ref.watch(programWorkEntryProvider(programId, null));
  final counts = ref.watch(programStakeholderCountsProvider(programId));
  return HostProgrammeShareState(
    access: access.value?.value,
    counts: counts.value,
    error: counts.error ?? access.error,
  );
}

/// The reads an attendance refresh invalidates: the programme and its
/// attendance report.
List<ProviderOrFamily> hostProgrammeAttendanceReads(String programId) => [
  ...hostProgrammeReads(programId),
  programAttendanceReportProvider(programId),
];

/// The reads a trip-ledger refresh invalidates: the programme and its trips.
List<ProviderOrFamily> hostProgrammeTripsReads(String programId) => [
  ...hostProgrammeReads(programId),
  programTripsStreamProvider(programId),
];

/// [hostProgrammeTripsReads] read again through a container captured before an
/// `await`.
void refreshHostProgrammeTripsIn(
  ProviderContainer container,
  String programId,
) => hostProgrammeTripsReads(programId).forEach(container.invalidate);

/// The reads a share refresh invalidates: the work entry and the
/// stakeholder counts.
List<ProviderOrFamily> hostProgrammeShareReads(String programId) => [
  programWorkEntryProvider(programId, null),
  programStakeholderCountsProvider(programId),
];
