// Empty, loading and failed states of program staff on the day: each entry
// draws the route's own screen with one read still waiting, refused, or
// answered with nothing. A search or a tab is typed or picked in the screen,
// so those entries draw its body with the search or tab already set.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/program_operations_notice.dart';
import 'package:catch_host_app/programs/staff/staff_alerts_body.dart';
import 'package:catch_host_app/programs/staff/staff_door_body.dart';
import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_host_app/programs/staff/staff_groups_screen.dart';
import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_room_list_body.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_room_list_state.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_lodging_providers.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_lodging_hotel_board.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' show Fake;

import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/staff_captures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';
import '../../support/programs/staff_live_fixtures.dart';

typedef _Live<T> = ({
  T value,
  DateTime? snapshotAt,
  DateTime? snapshotExpiresAt,
});

_Live<T> _live<T>(T value) =>
    (value: value, snapshotAt: null, snapshotExpiresAt: null);

final _failure = StateError('The read was refused');

AsyncValue<T> _failed<T>() => AsyncError<T>(_failure, StackTrace.empty);

const _noWork = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.none,
);

/// Every staff read answered with the wedding weekend, but for the ones given.
List<Object> _scope({
  AsyncValue<HostWorkAssignments>? work,
  AsyncValue<List<ProgramStaffInvite>> invites = const AsyncData([]),
  AsyncValue<_Live<ProgramArrivalsRoster>>? arrivals,
  AsyncValue<List<ProgramVendorOption>> vendors = const AsyncData(staffVendors),
  AsyncValue<ProgramHotelInbound>? inbound,
  AsyncValue<ProgramHotelRooms>? rooms,
  AsyncValue<_Live<ProgramDeparturesRoster>>? departures,
  AsyncValue<ProgramLodgingHotelBoard>? roomList,
  AsyncValue<ProgramOperationsState>? operations,
  ProgramOperationOutboxSummary outbox = hostStaffCaptureOverridesEmptyOutbox,
}) => [
  uidProvider.overrideWithValue(const AsyncData<String?>('pooja')),
  isObviouslyOfflineProvider.overrideWithValue(false),
  programOperationsStateProvider(staffProgramId).overrideWithValue(
    operations ?? AsyncData(ProgramOperationsState(outbox: outbox)),
  ),
  hostWorkAssignmentsProvider.overrideWithValue(
    work ?? AsyncData(staffAssignments()),
  ),
  myProgramStaffInvitesProvider.overrideWithValue(invites),
  programWorkEntryProvider(
    staffProgramId,
    null,
  ).overrideWithValue(AsyncData(_live(staffAccess()))),
  for (final pickup in [staffStationId, null])
    programArrivalsRosterViewProvider(
      staffProgramId,
      pickup,
    ).overrideWithValue(arrivals ?? AsyncData(_live(staffRoster()))),
  programTransportPlanViewProvider(
    staffProgramId,
    staffStationId,
  ).overrideWithValue(AsyncData(_live(staffPlan()))),
  programVendorsStreamProvider(staffProgramId).overrideWithValue(vendors),
  programHotelInboundStreamProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(inbound ?? AsyncData(staffInbound())),
  programHotelRoomsProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(rooms ?? AsyncData(staffRooms())),
  programDeparturesRosterViewProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(departures ?? AsyncData(_live(staffDepartures()))),
  programLodgingHotelBoardProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(roomList ?? AsyncData(staffHotelBoard())),
];

/// The wedding as its planner opens it.
ProgramWorkAccess _manager() {
  final access = staffAccess();
  return ProgramWorkAccess(
    programId: access.programId,
    organizerId: access.organizerId,
    title: access.title,
    kind: access.kind,
    timezone: access.timezone,
    status: access.status,
    actorRole: ProgramActorRole.manager,
    duties: const [],
    grantExpiresAt: null,
    capabilities: access.capabilities,
    pickupPoints: access.pickupPoints,
    hotels: access.hotels,
    functions: access.functions,
    vehicleClasses: access.vehicleClasses,
  );
}

const _noGuests = ProgramGuestListPage(
  programId: staffProgramId,
  guests: [],
  households: [],
  functionGuests: [],
  groups: [],
);

List<Object> _guests({
  ProgramWorkAccess? access,
  ProgramGuestListPage? page,
  AsyncValue<List<ProgramGuestGroupRow>> groups = const AsyncData([]),
}) => [
  uidProvider.overrideWithValue(const AsyncData<String?>('pooja')),
  isObviouslyOfflineProvider.overrideWithValue(false),
  programWorkEntryProvider(
    staffProgramId,
    null,
  ).overrideWithValue(AsyncData(_live(access ?? staffAccess()))),
  programGuestListProvider(staffProgramId).overrideWithValue(
    AsyncData(
      page ??
          ProgramGuestListPage(
            programId: staffProgramId,
            guests: [plannerGuests.guests.first],
            households: const [],
            functionGuests: const [],
            groups: const [],
          ),
    ),
  ),
  programGuestGroupListProvider(staffProgramId).overrideWithValue(groups),
  programHouseholdListProvider(
    staffProgramId,
  ).overrideWithValue(const AsyncData([])),
];

Widget _guestDesk() =>
    StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow);

final _nobodyLeaving = ProgramDeparturesRoster(
  programId: staffProgramId,
  hotelId: staffHotelId,
  hotelName: 'Lakeview Haveli',
  generatedAt: DateTime(2026, 12, 15, 9, 40),
  leavingSoon: 0,
  checkedOut: 0,
  lateCheckouts: 0,
  rows: const [],
);

final _noInbound = ProgramHotelInbound(
  accessExpiresAt: null,
  programId: staffProgramId,
  hotelId: staffHotelId,
  hotelName: 'Lakeview Haveli',
  generatedAt: staffDayNow,
  trips: const [],
  expectedLegs: const [],
);

final _noStays = ProgramHotelRooms(
  programId: staffProgramId,
  hotelId: staffHotelId,
  hotelName: 'Lakeview Haveli',
  accessExpiresAt: null,
  generatedAt: staffDayNow,
  roomBlocks: const [],
  stays: const [],
  unplacedGuests: const [],
);

class _Duties extends Fake implements EventGroupDutyRepository {
  _Duties(this.answer);

  final Future<EventGroupDuties> Function() answer;

  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) => answer();
}

List<Object> _groups(Future<EventGroupDuties> Function() answer) => [
  appClockProvider.overrideWithValue(
    AppClock.custom(() => DateTime.fromMillisecondsSinceEpoch(departureNow)),
  ),
  uidProvider.overrideWith((ref) => Stream.value(groupDutyStaff)),
  eventGroupDutyRepositoryProvider.overrideWithValue(_Duties(answer)),
];

/// The night screens' frame, for a body whose search or tab is set here.
Widget _night(String title, String kicker, Widget body) => CatchRoot(
  theme: CatchThemeMode.night,
  format: CatchFormat.nightsOut,
  child: CatchScreen(
    topBar: CatchTopBar(
      variant: CatchTopBarVariant.live,
      title: title,
      kicker: kicker,
      back: const CatchTopBarBack(),
    ),
    body: body,
  ),
);

Widget _alerts(StaffAlertsFilter filter) {
  final board = staffLiveBoard();
  return _night(
    'Alerts',
    'Aditi and Kabir’s wedding',
    StaffAlertsBody(
      status: StaffAlertsStatus.content,
      board: ProgramLiveBoard(
        programId: board.programId,
        generatedAt: board.generatedAt,
        now: board.now,
        tonight: board.tonight,
        expected: board.expected,
        atCurb: board.atCurb,
        disrupted: board.disrupted,
        alerts: [
          for (final alert in board.alerts)
            if (alert.state == ProgramAlertState.open && !alert.assignedToMe)
              alert,
        ],
        truncated: false,
      ),
      filter: filter,
      onFilter: (_) {},
      onAction: (_, _) {},
      onRetry: () {},
    ),
  );
}

/// The Sangeet's door before anyone is in.
Widget _door({
  StaffDoorFilter filter = StaffDoorFilter.expected,
  String query = '',
}) {
  final full = staffDoorView();
  return _night(
    'Sangeet',
    'Durbar hall · 8:12 PM',
    StaffDoorBody(
      state: StaffDoorState(
        status: StaffDoorStatus.content,
        view: ProgramDoorView(
          programId: full.programId,
          functionId: full.functionId,
          serverTime: full.serverTime,
          accessExpiresAt: null,
          function: full.function,
          counts: const ProgramDoorCounts(
            listedCount: 4,
            expectedHeads: 11,
            checkedInHeads: 0,
            checkedInParties: 0,
            noShowCount: 0,
            walkInCount: 0,
          ),
          guests: [
            for (final guest in full.guests)
              if (guest.invited && !guest.isCheckedIn) guest,
          ],
          journal: const [],
        ),
        filter: filter,
        query: query,
      ),
      party: 1,
      onFilter: (_) {},
      onSearch: (_) {},
      onSelect: (_) {},
      onParty: (_) {},
      onCheckIn: (_, _) {},
      onUndo: (_) {},
      onNoShow: (_) {},
      onRetry: () {},
    ),
  );
}

Widget _roomListNoMatch() => _night(
  'Room list',
  'Lakeview Haveli',
  StaffHotelRoomListBody(
    state: StaffHotelRoomListState.fromBoard(staffHotelBoard(), query: 'Zoya'),
    onSearch: (_) {},
    onRetry: () {},
  ),
);

Widget _savedChanges() => const Align(
  alignment: Alignment.bottomCenter,
  child: ProgramOperationReviewSheet(
    programId: staffProgramId,
    accountId: 'pooja',
    pickupPointId: null,
  ),
);

final staffStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'staff_work_beside_invite_loading',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      work: const AsyncLoading(),
      invites: AsyncData([staffInvite()]),
    ),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_work_beside_invite_failed',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      work: _failed(),
      invites: AsyncData([staffInvite()]),
    ),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_work_invites_failed',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(invites: _failed()),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_work_nothing_known',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      work: const AsyncData(_noWork),
      invites: _failed(),
    ),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_dispatch_arrivals_failed',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(arrivals: _failed()),
    builder: (context) => hostStaffDispatchCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_dispatch_vendors_loading',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(vendors: const AsyncLoading()),
    builder: (context) => hostStaffDispatchCapture(sheet: true),
  ),
  ScreenCaptureEntry(
    id: 'staff_dispatch_vendors_failed',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(vendors: _failed()),
    builder: (context) => hostStaffDispatchCapture(sheet: true),
  ),
  ScreenCaptureEntry(
    id: 'staff_dispatch_vendors_none',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(vendors: const AsyncData([])),
    builder: (context) => hostStaffDispatchCapture(sheet: true),
  ),
  ScreenCaptureEntry(
    id: 'staff_arrivals_failed_with_saved_work',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      arrivals: _failed(),
      outbox: staffOfflineOutbox(),
    ),
    builder: (context) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_arrivals_loading_with_saved_work',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      arrivals: const AsyncLoading(),
      outbox: staffOfflineOutbox(),
    ),
    builder: (context) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_guests_locked',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(),
    builder: (context) => _guestDesk(),
  ),
  ScreenCaptureEntry(
    id: 'staff_guests_groups_loading',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(
      access: _manager(),
      groups: const AsyncLoading(),
    ),
    builder: (context) => _guestDesk(),
  ),
  ScreenCaptureEntry(
    id: 'staff_guests_groups_failed',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(access: _manager(), groups: _failed()),
    builder: (context) => _guestDesk(),
  ),
  ScreenCaptureEntry(
    id: 'staff_guests_none',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(access: _manager(), page: _noGuests),
    builder: (context) => _guestDesk(),
  ),
  ScreenCaptureEntry(
    id: 'staff_alerts_mine_empty',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _alerts(StaffAlertsFilter.mine),
  ),
  ScreenCaptureEntry(
    id: 'staff_alerts_done_empty',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _alerts(StaffAlertsFilter.done),
  ),
  ScreenCaptureEntry(
    id: 'staff_door_search_no_match',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _door(query: 'Zoya'),
  ),
  ScreenCaptureEntry(
    id: 'staff_door_nobody_in',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _door(filter: StaffDoorFilter.checkedIn),
  ),
  ScreenCaptureEntry(
    id: 'staff_door_no_walk_ins',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _door(filter: StaffDoorFilter.walkIns),
  ),
  ScreenCaptureEntry(
    id: 'staff_departures_loading',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(departures: const AsyncLoading()),
    builder: (context) => hostStaffDeparturesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_departures_error',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(departures: _failed()),
    builder: (context) => hostStaffDeparturesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_departures_empty',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(departures: AsyncData(_live(_nobodyLeaving))),
    builder: (context) => hostStaffDeparturesCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_desk_quiet',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      inbound: AsyncData(_noInbound),
      rooms: AsyncData(_noStays),
    ),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_desk_waiting_loading',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      inbound: AsyncData(_noInbound),
      rooms: const AsyncLoading(),
    ),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_desk_waiting_failed',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(inbound: AsyncData(_noInbound), rooms: _failed()),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_room_list_loading',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(roomList: const AsyncLoading()),
    builder: (context) => hostStaffHotelRoomsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_room_list_error',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(roomList: _failed()),
    builder: (context) => hostStaffHotelRoomsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_room_list_empty',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(
      roomList: const AsyncData(
        ProgramLodgingHotelBoard(hotelLabel: 'Lakeview Haveli', rooms: []),
      ),
    ),
    builder: (context) => hostStaffHotelRoomsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'staff_hotel_room_list_no_match',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _roomListNoMatch(),
  ),
  ScreenCaptureEntry(
    id: 'staff_saved_changes_empty',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(),
    builder: (context) => _savedChanges(),
  ),
  ScreenCaptureEntry(
    id: 'staff_saved_changes_loading',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(operations: const AsyncLoading()),
    builder: (context) => _savedChanges(),
  ),
  ScreenCaptureEntry(
    id: 'staff_saved_changes_failed',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _scope(operations: _failed()),
    builder: (context) => _savedChanges(),
  ),
  ScreenCaptureEntry(
    id: 'staff_groups_loading',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._groups(() async => throw _failure),
      authenticatedSessionProvider.overrideWithValue(const AsyncLoading()),
    ],
    builder: (context) => const StaffGroupsScreen(
      organizerId: 'org-1',
      eventId: 'event-1',
      hasDoor: false,
    ),
  ),
  ScreenCaptureEntry(
    id: 'staff_groups_error',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _groups(() async => throw _failure),
    builder: (context) => const StaffGroupsScreen(
      organizerId: 'org-1',
      eventId: 'event-1',
      hasDoor: false,
    ),
  ),
];
