import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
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
  });

  /// Builds the list from the work access and the live guest list. A
  /// manager or a coordinator manages guests and groups; the guest
  /// relations and communications duties send household links.
  factory StaffGuestsState.from({
    required ProgramWorkAccess access,
    required ProgramGuestListPage? page,
    required DateTime now,
    List<ProgramGuestGroupRow>? groups,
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
    final byHousehold = <String, List<ProgramGuestRow>>{};
    final unaffiliated = <ProgramGuestRow>[];
    for (final guest in page.guests) {
      final id = guest.householdId;
      if (id == null) {
        unaffiliated.add(guest);
      } else {
        byHousehold.putIfAbsent(id, () => []).add(guest);
      }
    }
    final archived = access.status == ProgramStatus.archived;
    return StaffGuestsState(
      status: StaffGuestsStatus.content,
      title: access.title,
      // Nobody owes an answer for a function that is off.
      functions: [
        for (final function in access.functions)
          if (function.status != ProgramFunctionStatus.cancelled) function,
      ],
      hotels: access.hotels,
      households: [
        for (final household in page.households)
          if (byHousehold[household.householdId] case final members?)
            StaffGuestsHousehold(household: household, members: members),
      ]..sort((a, b) => a.household.label.compareTo(b.household.label)),
      unaffiliated: unaffiliated
        ..sort((a, b) => a.displayName.compareTo(b.displayName)),
      groups: groups ?? (page.groups.isEmpty ? null : page.groups),
      allHouseholds: households ?? page.households,
      rows: {
        for (final row in page.functionGuests)
          (row.guestId, row.functionId): row,
      },
      canManage:
          !archived &&
          (access.isManager ||
              access.hasDuty(ProgramStaffDuty.programCoordinator, now: now)),
      canShareLinks:
          !archived &&
          (access.hasDuty(ProgramStaffDuty.guestRelations, now: now) ||
              access.hasDuty(ProgramStaffDuty.communications, now: now)),
    );
  }

  /// The shape of the list while it loads, never shown as text.
  static const sample = StaffGuestsState(
    status: StaffGuestsStatus.content,
    households: [_sampleFamily, _sampleSecondFamily],
  );

  final StaffGuestsStatus status;
  final String? title;
  final List<ProgramFunction> functions;
  final List<ProgramHotel> hotels;
  final List<StaffGuestsHousehold> households;
  final List<ProgramGuestRow> unaffiliated;

  /// Every group and household, empty ones included, for Add guest and the
  /// group list. Groups are null until they are read, which is not the same as
  /// having none.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHouseholdRow> allHouseholds;

  /// Each guest's join row for each function, keyed (guest, function).
  final Map<(String, String), ProgramFunctionGuestRow> rows;

  /// Add guest and the group sheets.
  final bool canManage;

  /// Send their link.
  final bool canShareLinks;
  final Object? error;

  /// [guest]'s answer for [function].
  HostProgramReply reply(ProgramGuestRow guest, ProgramFunction function) =>
      hostProgramJoinReply(rows[(guest.guestId, function.functionId)]);

  int get guestCount =>
      unaffiliated.length +
      households.fold(0, (sum, household) => sum + household.members.length);

  /// Guests who have not replied for at least one function.
  int get waitingCount =>
      unaffiliated.where(waitsFor).length +
      households.fold(
        0,
        (sum, household) => sum + household.members.where(waitsFor).length,
      );

  /// Whether [guest] still owes a reply.
  bool waitsFor(ProgramGuestRow guest) => functions.any(
    (function) => reply(guest, function) == HostProgramReply.noReply,
  );

  /// The households with the members to show, then the guests with none. A
  /// [search] finds a guest by name, or a whole household by its own.
  List<({ProgramHouseholdRow? household, List<ProgramGuestRow> members})>
  families({String search = '', bool waitingOnly = false}) {
    final query = search.trim().toLowerCase();
    List<ProgramGuestRow> shown(List<ProgramGuestRow> members, String label) =>
        [
          for (final guest in members)
            if ((query.isEmpty ||
                    label.toLowerCase().contains(query) ||
                    guest.displayName.toLowerCase().contains(query)) &&
                (!waitingOnly || waitsFor(guest)))
              guest,
        ];
    return [
      for (final entry in households)
        (
          household: entry.household,
          members: shown(entry.members, entry.household.label),
        ),
      (household: null, members: shown(unaffiliated, '')),
    ].where((family) => family.members.isNotEmpty).toList();
  }
}

const _sampleFamily = StaffGuestsHousehold(
  household: ProgramHouseholdRow(
    householdId: 'loading-1',
    label: CatchSkeleton.samplePersonName,
    memberGuestIds: [],
    revision: 0,
  ),
  members: [_sampleGuest, _sampleSecondGuest],
);

const _sampleSecondFamily = StaffGuestsHousehold(
  household: ProgramHouseholdRow(
    householdId: 'loading-2',
    label: CatchSkeleton.samplePersonName,
    memberGuestIds: [],
    revision: 0,
  ),
  members: [_sampleThirdGuest],
);

const _sampleGuest = ProgramGuestRow(
  guestId: 'loading-1',
  displayName: CatchSkeleton.samplePersonName,
  groupIds: [],
  invitationStatus: 'invited',
  rsvpStatus: 'pending',
  revision: 0,
);

const _sampleSecondGuest = ProgramGuestRow(
  guestId: 'loading-2',
  displayName: CatchSkeleton.sampleRecordTitle,
  groupIds: [],
  invitationStatus: 'invited',
  rsvpStatus: 'pending',
  revision: 0,
);

const _sampleThirdGuest = ProgramGuestRow(
  guestId: 'loading-3',
  displayName: CatchSkeleton.samplePersonName,
  groupIds: [],
  invitationStatus: 'invited',
  rsvpStatus: 'pending',
  revision: 0,
);
