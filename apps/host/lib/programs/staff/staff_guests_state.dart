import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';

/// Where the staff guest list is.
enum StaffGuestsStatus {
  loading,

  /// The guest list for someone who may read it.
  content,

  /// Signed in, but holding neither a manager role nor the guest relations
  /// duty.
  locked,
  error,
}

/// One household on the staff guest list, with its members.
@immutable
class StaffGuestsHousehold {
  const StaffGuestsHousehold({required this.household, required this.members});

  final ProgramHouseholdRow household;
  final List<ProgramGuestRow> members;
}

/// The staff guest list as plain values: the program's functions, its
/// households with their members, the guests with no household, the
/// groups, each guest's answer per function, and what this person may do.
@immutable
class StaffGuestsState {
  const StaffGuestsState({
    required this.status,
    this.title,
    this.functions = const <ProgramFunction>[],
    this.hotels = const <ProgramHotel>[],
    this.households = const <StaffGuestsHousehold>[],
    this.unaffiliated = const <ProgramGuestRow>[],
    this.groups,
    this.allHouseholds = const <ProgramHouseholdRow>[],
    this.rows = const <(String, String), ProgramFunctionGuestRow>{},
    this.canManage = false,
    this.canShareLinks = false,
    this.error,
    this.groupsError,
  });

  /// Builds the list from the work access and the live guest list. A
  /// manager or a coordinator manages guests and groups; the guest
  /// relations and communications duties send household links.
  factory StaffGuestsState.from({
    required ProgramWorkAccess access,
    required ProgramGuestListPage? page,
    required DateTime now,
    List<ProgramGuestGroupRow>? groups,
    Object? groupsError,
    List<ProgramHouseholdRow>? households,
  }) {
    final open =
        access.isManager ||
        access.hasDuty(ProgramStaffDuty.guestRelations, now: now);
    if (!open) {
      return StaffGuestsState(
        status: StaffGuestsStatus.locked,
        title: access.title,
      );
    }
    if (page == null) {
      return StaffGuestsState(
        status: StaffGuestsStatus.loading,
        title: access.title,
      );
    }
    final known = {
      for (final household in page.households) household.householdId,
    };
    final byHousehold = <String, List<ProgramGuestRow>>{};
    final unaffiliated = <ProgramGuestRow>[];
    for (final guest in page.guests) {
      final id = guest.householdId;
      // A guest whose household did not come with the list is still a guest.
      if (id == null || !known.contains(id)) {
        unaffiliated.add(guest);
      } else {
        byHousehold.putIfAbsent(id, () => []).add(guest);
      }
    }
    final archived = access.status == ProgramStatus.archived;
    final manages =
        access.isManager ||
        access.hasDuty(ProgramStaffDuty.programCoordinator, now: now);
    return StaffGuestsState(
      status: StaffGuestsStatus.content,
      title: access.title,
      functions: access.functions,
      hotels: access.hotels,
      households: [
        for (final household in page.households)
          if (byHousehold[household.householdId] case final members?)
            StaffGuestsHousehold(household: household, members: members),
      ]..sort((a, b) => a.household.label.compareTo(b.household.label)),
      unaffiliated: unaffiliated
        ..sort((a, b) => a.displayName.compareTo(b.displayName)),
      groups: groups ?? (manages && page.groups.isEmpty ? null : page.groups),
      groupsError: groupsError,
      allHouseholds: households ?? page.households,
      rows: {
        for (final row in page.functionGuests)
          (row.guestId, row.functionId): row,
      },
      canManage: !archived && manages,
      canShareLinks:
          !archived &&
          (access.hasDuty(ProgramStaffDuty.guestRelations, now: now) ||
              access.hasDuty(ProgramStaffDuty.communications, now: now)),
    );
  }

  final StaffGuestsStatus status;
  final String? title;
  final List<ProgramFunction> functions;
  final List<ProgramHotel> hotels;
  final List<StaffGuestsHousehold> households;
  final List<ProgramGuestRow> unaffiliated;

  /// Every group and household, empty ones included, for Add guest and the
  /// group list. Groups are null until they are read, which is not the same as
  /// having none; only someone who manages them has a list of their own to wait
  /// for, and [groupsError] says why it could not be read.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHouseholdRow> allHouseholds;

  /// Each guest's join row for each function, keyed (guest, function).
  final Map<(String, String), ProgramFunctionGuestRow> rows;

  /// Add guest and the group sheets.
  final bool canManage;

  /// Send their link.
  final bool canShareLinks;
  final Object? error;
  final Object? groupsError;

  /// [guest]'s answer for [function].
  HostProgramReply reply(ProgramGuestRow guest, ProgramFunction function) =>
      hostProgramJoinReply(rows[(guest.guestId, function.functionId)]);
}
