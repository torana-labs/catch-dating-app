import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/programmes.dart';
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
