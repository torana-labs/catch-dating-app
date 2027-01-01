import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// One program read beside the program itself.
@immutable
class HostProgramReport<T> {
  const HostProgramReport({required this.program, this.value, this.error});

  final HostProgramState program;
  final T? value;
  final Object? error;

  HostProgramStatus get status {
    if (program.status != HostProgramStatus.ready) return program.status;
    if (value == null && error != null) return HostProgramStatus.error;
    if (value == null) return HostProgramStatus.loading;
    return HostProgramStatus.ready;
  }

  /// A function name by id.
  String functionName(String functionId) =>
      program.function(functionId)?.name ?? functionId;
}

/// Everyone on the team, and everyone invited who hasn't joined yet; [invites]
/// is null when that list could not be read.
typedef HostProgramTeam = ({
  ProgramStaffList staff,
  List<ProgramStaffInvite>? invites,
});

/// The counts-only view a family viewer reads.
@immutable
class HostProgramShareState {
  const HostProgramShareState({this.access, this.counts, this.error});

  final ProgramWorkAccess? access;
  final ProgramStakeholderCounts? counts;
  final Object? error;

  HostProgramStatus get status {
    if (counts != null && access != null) return HostProgramStatus.ready;
    if (error != null) return HostProgramStatus.error;
    return HostProgramStatus.loading;
  }

  String functionName(String functionId) =>
      access?.functions
          .where((function) => function.functionId == functionId)
          .firstOrNull
          ?.name ??
      functionId;

  String hotelName(String hotelId) =>
      access?.hotels
          .where((hotel) => hotel.hotelId == hotelId)
          .firstOrNull
          ?.name ??
      hotelId;
}

/// The shape of the attendance page while it loads, never shown as text.
final hostProgramAttendanceSample = ProgramAttendanceReport(
  programId: '',
  serverTime: DateTime(2026),
  accessExpiresAt: null,
  programGuests: 200,
  programInvitedGuests: 200,
  programAttendingGuests: 180,
  programCheckedInGuests: 160,
  programNoShowGuests: 20,
  functions: [
    for (final id in _sampleFunctions)
      ProgramFunctionAttendance(
        functionId: id,
        invitedGuests: 200,
        respondedGuests: 190,
        attendingGuests: 180,
        attendingHeads: 180,
        maybeGuests: 0,
        declinedGuests: 10,
        noResponseGuests: 10,
        checkedInGuests: 160,
        checkedInHeads: 160,
        noShowGuests: 20,
        expectedGuests: 180,
        walkInGuests: 0,
        walkInHeads: 0,
        exceptions: const ProgramAttendanceExceptions(
          invitedNoResponseGuestIds: [],
          declinedCheckedInGuestIds: [],
          noShowGuestIds: [],
          walkInGuestIds: [],
        ),
      ),
  ],
);

/// The shape of the shared numbers while they load, never shown as text.
final hostProgramShareSample = HostProgramShareState(
  counts: ProgramStakeholderCounts(
    programId: '',
    serverTime: DateTime(2026),
    accessExpiresAt: null,
    guestCount: 200,
    householdCount: 80,
    functions: [
      for (final id in _sampleFunctions)
        ProgramFunctionCounts(
          functionId: id,
          status: ProgramFunctionStatus.scheduled,
          invitedCount: 200,
          rsvpPending: 0,
          rsvpAttending: 180,
          rsvpDeclined: 20,
          rsvpMaybe: 0,
          expectedHeads: 190,
          checkedInHeads: 0,
          noShowCount: 0,
        ),
    ],
    hotels: const [],
  ),
);

/// Three different ids, since a function with no name shows its id.
const _sampleFunctions = [
  CatchSkeleton.sampleRecordTitle,
  CatchSkeleton.sampleMetadataText,
  CatchSkeleton.sampleLocationText,
];
