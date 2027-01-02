// The loading, error and empty states of Host screens whose full-data
// captures live elsewhere in this catalog. Each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing. The
// People filter sheet is here too, beside People's other states.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_forms/domain/forms/host_form_share.dart';
import 'package:catch_host_app/door/door_controller.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/moments/organizer_moments_controller.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/forms/form_automations_screen.dart';
import 'package:catch_host_app/forms/form_preview_screen.dart';
import 'package:catch_host_app/forms/form_screen.dart';
import 'package:catch_host_app/forms/form_share_screen.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/host_response_review_detail.dart';
import 'package:catch_host_app/forms/response_screen.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_entry_view_model.dart';
import 'package:catch_host_app/live/rehearsal/host_event_rehearsal_start_screen.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_state.dart';
import 'package:catch_host_app/organizer/memberships_screen.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/people/automations_controller.dart';
import 'package:catch_host_app/people/automations_screen.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_host_app/people/compose_controller.dart';
import 'package:catch_host_app/people/compose_screen.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/saved_group_screen.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_screen.dart';
import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/planner/programs_home_screen.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_requests_sheet.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/organizer/organizer_captures.dart';
import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';
import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/staff_captures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../shared/door_capture.dart';
import '../shared/host_routed_shell_capture.dart';

final _failure = StateError('The read was refused');

// ---- Tabs -----------------------------------------------------------------

final _organizer = HostOperationsFixtures.primaryOrganizer;
final _now = DateTime(2026, 10, 27, 16);

List<Object> _signedIn({List<OrganizerRefund> refunds = const []}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    refunds: refunds,
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
  ),
];

/// Today with every read of its own answered as [state].
List<Object> _today(
  HostTodayState state, {
  List<OrganizerRefund> refunds = const [],
}) => [
  ..._signedIn(refunds: refunds),
  hostTodayControllerProvider(
    HostTodayRequest(
      organizerId: _organizer.id,
      accountId: HostOperationsFixtures.hostUid,
      now: _now,
      cityName: _organizer.location,
    ),
  ).overrideWithValue(state),
];

HostRoutedShellCapture _todayScreen() => HostRoutedShellCapture(
  initialLocation: '/host/today',
  activeIndex: 0,
  child: HostTodayScreen(initialOrganizerId: _organizer.id, now: _now),
);

List<Object> _events(HostEventsState state) => [
  ..._signedIn(),
  hostEventsControllerProvider(
    HostEventsRequest(organizerId: _organizer.id, now: _now),
  ).overrideWithValue(state),
];

HostRoutedShellCapture _eventsScreen() => HostRoutedShellCapture(
  initialLocation: '/host/events',
  activeIndex: 1,
  child: HostEventsTabScreen(initialOrganizerId: _organizer.id, now: _now),
);

List<Object> _peopleScope() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  for (final id in [null, peopleOrganizer.id])
    hostPeopleOrganizerProvider(id).overrideWithValue(peopleOrganizerScope),
];

List<Object> _people(HostPeopleState state) => [
  ..._peopleScope(),
  hostPeopleControllerProvider(
    HostPeopleRequest(organizerId: peopleOrganizer.id),
  ).overrideWithValue(state),
];

/// The Organizer tab before its organizer is read, or after that failed.
List<Object> _organizerScope({Object? error}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  hostOrganizerScopeProvider().overrideWithValue((
    scope: null,
    gap: error == null
        ? HostOrganizerScopeGap.loading
        : HostOrganizerScopeGap.organizersError,
    error: error,
  )),
];

/// A signed-in account that has no organizer yet.
List<Object> _noOrganizer() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  hostOrganizerScopeProvider().overrideWithValue((
    scope: const HostOrganizerScope(
      uid: HostOperationsFixtures.hostUid,
      organizers: [],
      organizer: null,
    ),
    gap: null,
    error: null,
  )),
];

// ---- People pages ---------------------------------------------------------

List<Object> _compose(HostComposeState state) => [
  ..._peopleScope(),
  hostComposeControllerProvider(
    HostComposeRequest(organizerId: peopleOrganizer.id, now: peopleNow),
  ).overrideWithValue(state),
];

List<Object> _person(HostPersonState state) => [
  ..._peopleScope(),
  hostPersonControllerProvider(
    peopleOrganizer.id,
    'rk',
  ).overrideWithValue(state),
];

List<Object> _savedGroup(HostSavedGroupState state) => [
  ..._peopleScope(),
  hostSavedGroupControllerProvider(
    peopleOrganizer.id,
    'trivia',
  ).overrideWithValue(state),
];

List<Object> _automations(HostAutomationsState state) => [
  ..._peopleScope(),
  hostAutomationsControllerProvider(
    peopleOrganizer.id,
    DateTime(peopleNow.year, peopleNow.month),
  ).overrideWithValue(state),
  hostEventMessagesProvider(
    peopleOrganizer.id,
  ).overrideWithValue(eventMessagesState),
];

// ---- Forms and answers ----------------------------------------------------

const _formId = 'saturday-social-application';

class _Editor extends HostFormEditorController {
  _Editor(this._read);

  final Future<HostFormEditorState> Function() _read;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) =>
      _read();
}

List<Object> _form(Future<HostFormEditorState> Function() read) => [
  ..._signedIn(),
  hostFormEditorControllerProvider(
    _organizer.id,
    _formId,
  ).overrideWith(() => _Editor(read)),
];

List<Object> _formShare(AsyncValue<HostFormShareAssets> value) => [
  ..._form(() => Completer<HostFormEditorState>().future),
  hostFormShareAssetsControllerProvider(
    organizerId: _organizer.id,
    formId: _formId,
  ).overrideWithValue(value),
];

class _FormRules extends HostFormAutomationsController {
  _FormRules(this._read);

  final Future<HostFormAutomationsState> Function() _read;

  @override
  Future<HostFormAutomationsState> build(String organizerId, String? formId) =>
      _read();
}

List<Object> _formRules(Future<HostFormAutomationsState> Function() read) => [
  ..._form(() => Completer<HostFormEditorState>().future),
  hostFormAutomationsControllerProvider.overrideWith2((_) => _FormRules(read)),
];

const _responseKey = (responseId: 'response-one', applicationId: null);

List<Object> _response(AsyncValue<HostResponseReviewDetail> value) => [
  ..._signedIn(),
  hostResponseReviewDetailProvider((
    organizerId: _organizer.id,
    responseId: _responseKey.responseId,
    applicationId: null,
  )).overrideWithValue(value),
];

List<Object> _application(AsyncValue<HostResponseReviewDetail> value) => [
  ..._signedIn(),
  hostResponseReviewDetailProvider((
    organizerId: _organizer.id,
    responseId: null,
    applicationId: 'application-one',
  )).overrideWithValue(value),
];

// ---- Event pages ----------------------------------------------------------

List<Object> _door(DoorState state) => [
  ...doorCaptureOverrides(),
  doorControllerProvider(doorEvent.id).overrideWithValue(state),
];

const _momentScope = OrganizerMomentScope.event('long-monsoon-trivia');

class _Moments extends OrganizerMomentsController {
  _Moments(this._read);

  final Stream<OrganizerMomentsState> Function() _read;

  @override
  Stream<OrganizerMomentsState> build(OrganizerMomentScope scope) => _read();
}

List<Object> _moments(Stream<OrganizerMomentsState> Function() read) => [
  ..._signedIn(),
  organizerMomentsControllerProvider(
    _momentScope,
  ).overrideWith(() => _Moments(read)),
];

List<Object> _rehearsalEntry(AsyncValue<EventRehearsalEntryData> value) => [
  eventRehearsalEntryProvider('capture-club', null).overrideWithValue(value),
];

List<Object> _practice(AsyncValue<EventRehearsalBootstrap> value) => [
  eventRehearsalProvider('capture-rehearsal').overrideWithValue(value),
];

// ---- Memberships ----------------------------------------------------------

class _Memberships extends HostMembershipsController {
  _Memberships(this._read);

  final Future<HostMembershipsState> Function() _read;

  @override
  Future<HostMembershipsState> build(String organizerId) => _read();
}

List<Object> _memberships(Future<HostMembershipsState> Function() read) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [organizerCaptureOrganizer],
    ownedOrganizers: [organizerCaptureOrganizer],
  ),
  hostMembershipsControllerProvider(
    organizerCaptureOrganizer.id,
  ).overrideWith(() => _Memberships(read)),
];

const _noPlans = HostMembershipsState(
  program: HostMembershipProgramView(
    enabled: true,
    testMode: false,
    billingPause: HostMembershipBillingPauseState.active,
    memberCount: 0,
    routeAccountReady: true,
    feeConfigured: true,
    exists: true,
    paymentMode: HostMembershipPaymentMode.hostCollected,
  ),
  plans: [],
);

// ---- Staff work -----------------------------------------------------------

typedef _Live<T> = ({
  T value,
  DateTime? snapshotAt,
  DateTime? snapshotExpiresAt,
});

_Live<T> _live<T>(T value) =>
    (value: value, snapshotAt: null, snapshotExpiresAt: null);

List<Object> _work() => [
  myProgramStaffInvitesProvider.overrideWithValue(const AsyncData([])),
  uidProvider.overrideWithValue(const AsyncData<String?>('pooja')),
  isObviouslyOfflineProvider.overrideWithValue(false),
  programOperationsStateProvider(
    staffProgramId,
  ).overrideWithValue(const AsyncData(ProgramOperationsState())),
];

List<Object> _access([AsyncValue<_Live<ProgramWorkAccess>>? value]) => [
  ..._work(),
  programWorkEntryProvider(
    staffProgramId,
    null,
  ).overrideWithValue(value ?? AsyncData(_live(staffAccess()))),
];

/// The wedding with no duty given to this person yet.
ProgramWorkAccess _noDuties() {
  final access = staffAccess();
  return ProgramWorkAccess(
    programId: access.programId,
    organizerId: access.organizerId,
    title: access.title,
    kind: access.kind,
    timezone: access.timezone,
    status: access.status,
    actorRole: access.actorRole,
    duties: const [],
    grantExpiresAt: access.grantExpiresAt,
    capabilities: access.capabilities,
    pickupPoints: const [],
    hotels: const [],
    functions: const [],
    vehicleClasses: const [],
  );
}

List<Object> _assignments(AsyncValue<HostWorkAssignments> value) => [
  ..._work(),
  hostWorkAssignmentsProvider.overrideWithValue(value),
];

final _noArrivals = ProgramArrivalsRoster(
  programId: staffProgramId,
  accessExpiresAt: null,
  pickupPointId: staffStationId,
  generatedAt: staffDayNow,
  rows: const [],
  vehicleClasses: staffVehicles,
);

final _noCars = ProgramTransportPlan(
  programId: staffProgramId,
  accessExpiresAt: null,
  pickupPointId: staffStationId,
  generatedAt: staffDayNow,
  groups: const [],
  unassigned: const [],
);

List<Object> _arrivals(AsyncValue<_Live<ProgramArrivalsRoster>> value) => [
  ..._access(),
  programArrivalsRosterViewProvider(
    staffProgramId,
    staffStationId,
  ).overrideWithValue(value),
];

List<Object> _dispatch(
  AsyncValue<_Live<ProgramTransportPlan>> plan,
  AsyncValue<_Live<ProgramArrivalsRoster>> roster,
) => [
  ..._arrivals(roster),
  programTransportPlanViewProvider(
    staffProgramId,
    staffStationId,
  ).overrideWithValue(plan),
  programVendorsStreamProvider(
    staffProgramId,
  ).overrideWithValue(const AsyncData(staffVendors)),
];

List<Object> _hotel(AsyncValue<ProgramHotelInbound> value) => [
  ..._access(),
  programHotelInboundStreamProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(value),
  programHotelRoomsProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWith((ref) => Stream.value(staffRooms())),
];

final _noInbound = ProgramHotelInbound(
  accessExpiresAt: null,
  programId: staffProgramId,
  hotelId: staffHotelId,
  hotelName: 'Lakeview Haveli',
  generatedAt: staffDayNow,
  trips: const [],
  expectedLegs: const [],
);

List<Object> _functionDoor(AsyncValue<_Live<ProgramDoorView>> value) => [
  ..._access(),
  programFunctionDoorViewWithSnapshotProvider(
    staffProgramId,
    staffSangeetId,
  ).overrideWithValue(value),
];

ProgramDoorView _nobodyListed() {
  final full = staffDoorView();
  return ProgramDoorView(
    programId: full.programId,
    functionId: full.functionId,
    serverTime: full.serverTime,
    accessExpiresAt: null,
    function: full.function,
    counts: const ProgramDoorCounts(
      listedCount: 0,
      expectedHeads: 0,
      checkedInHeads: 0,
      checkedInParties: 0,
      noShowCount: 0,
      walkInCount: 0,
    ),
    guests: const [],
    journal: const [],
  );
}

List<Object> _attention(AsyncValue<_Live<ProgramLiveBoard>> value) => [
  ..._access(),
  programLiveBoardViewProvider(staffProgramId).overrideWithValue(value),
];

final _allQuiet = ProgramLiveBoard(
  programId: staffProgramId,
  generatedAt: staffNightNow,
  now: null,
  tonight: const [],
  expected: 0,
  atCurb: 0,
  disrupted: 0,
  alerts: const [],
  truncated: false,
);

// ---- Planner --------------------------------------------------------------

List<Object> _planner() => [
  appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
  uidProvider.overrideWithValue(const AsyncData<String?>('meher')),
];

/// A wedding just made: no functions, hotels, pickups or guests yet.
final _newProgram = HostProgramState(
  status: HostProgramStatus.ready,
  detail: OrganizerProgramDetail(
    program: plannerProgram,
    functions: const [],
    pickupPoints: const [],
    hotels: const [],
    counts: const {},
  ),
  guests: const ProgramGuestListPage(
    programId: plannerProgramId,
    guests: [],
    households: [],
    functionGuests: [],
    groups: [],
  ),
);

final _refusedProgram = HostProgramState(
  status: HostProgramStatus.error,
  error: _failure,
);

List<Object> _program(HostProgramState state) => [
  ..._planner(),
  hostProgramControllerProvider(plannerProgramId).overrideWithValue(state),
  programPlannedMessagesProvider(plannerProgramId).overrideWith(
    (ref) => Stream.value(const ProgramPlannedMessages(messages: [])),
  ),
  programWorkEntryProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(AsyncData(_live(staffAccess()))),
  programGuestGroupListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
  programHouseholdListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
];

List<Object> _programs(AsyncValue<List<OrganizerProgramListRow>> value) => [
  ..._planner(),
  organizerProgramRowsStreamProvider(
    plannerOrganizerId,
  ).overrideWithValue(value),
];

List<Object> _rooms(HostProgramRoomsState state) => [
  ..._planner(),
  ...plannerProgramReads,
  hostProgramRoomsControllerProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(state),
];

List<Object> _trips({ProgramTripList? trips, Object? error}) => [
  ..._planner(),
  hostProgramTripsControllerProvider(plannerProgramId).overrideWithValue(
    HostProgramReport(program: plannerState, value: trips, error: error),
  ),
];

final hostStatePageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_today_loading',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(const HostTodayState.loading()),
    builder: (context) => _todayScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_error',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(
      HostTodayState(status: HostTodayStatus.error, error: _failure),
    ),
    builder: (context) => _todayScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_empty',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(
      const HostTodayState(status: HostTodayStatus.empty),
    ),
    builder: (context) => _todayScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_refunds',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(
      const HostTodayState(status: HostTodayStatus.empty),
      refunds: [
        for (final (index, amountMinor, days) in const [
          (1, 120000, 4),
          (2, 60000, 0),
        ])
          OrganizerRefund(
            source: OrganizerRefundSource.publicEvent,
            paymentId: 'pp_${'$index' * 32}',
            amountMinor: amountMinor,
            currency: 'INR',
            dueSince: _now.subtract(Duration(days: days, hours: 2)),
          ),
      ],
    ),
    builder: (context) => _todayScreen(),
  ),
  // A request opened from Today: its facts and the steps that led to it.
  ScreenCaptureEntry(
    id: 'host_today_request',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (context) => CatchRoot(
      child: Scaffold(
        body: HostTodayRequestsBody(
          initialFocus: const HostTodayRequestFocus(
            eventId: 'tonight',
            kind: HostRequestKind.request,
          ),
          requests: HostRequests(
            complete: true,
            rows: [
              todayRequest(
                'zoya',
                HostRequestKind.request,
                name: 'Zoya Merchant',
                attended: 3,
              ),
              todayRequest(
                'ishaan',
                HostRequestKind.request,
                name: 'Ishaan Bose',
              ),
            ],
          ),
          now: todayNow,
          onLetIn: (_) {},
          onDecline: (_) {},
          onOffer: (_) {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_events_loading',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(const HostEventsState.loading()),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_error',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(status: HostEventsStatus.error, error: _failure),
    ),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_empty',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      const HostEventsState(status: HostEventsStatus.ready),
    ),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_filter_sheet',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _peopleScope(),
    builder: (context) => hostPeopleFilterCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_removed_sheet',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _peopleScope(),
    builder: (context) => hostRemovedPeopleCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_loading',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(
      const HostPeopleState(status: HostPeopleStatus.loading),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_error',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(
      HostPeopleState(status: HostPeopleStatus.error, error: _failure),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_people_empty',
    routeIds: const <String>['hostAudienceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _people(
      const HostPeopleState(status: HostPeopleStatus.ready),
    ),
    builder: (context) => const HostPeopleScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_error',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _organizerScope(error: _failure),
    builder: (context) => const OrganizerScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_empty',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _noOrganizer(),
    builder: (context) => const OrganizerScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_tab_loading',
    routeIds: const <String>['hostOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _organizerScope(),
    builder: (context) => const OrganizerScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_compose_loading',
    routeIds: const <String>['hostNewMessageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _compose(const HostComposeState.loading()),
    builder: (context) =>
        HostComposeScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_compose_error',
    routeIds: const <String>['hostNewMessageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _compose(
      HostComposeState(status: HostComposeStatus.error, error: _failure),
    ),
    builder: (context) =>
        HostComposeScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_compose_empty',
    routeIds: const <String>['hostNewMessageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _compose(
      const HostComposeState(status: HostComposeStatus.noEvent),
    ),
    builder: (context) =>
        HostComposeScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_person_loading',
    routeIds: const <String>['hostCustomerDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _person(const HostPersonState.loading()),
    builder: (context) =>
        HostPersonScreen(organizerId: peopleOrganizer.id, contactId: 'rk'),
  ),
  ScreenCaptureEntry(
    id: 'host_person_error',
    routeIds: const <String>['hostCustomerDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _person(
      HostPersonState(status: HostPersonStatus.error, error: _failure),
    ),
    builder: (context) =>
        HostPersonScreen(organizerId: peopleOrganizer.id, contactId: 'rk'),
  ),
  ScreenCaptureEntry(
    id: 'host_saved_group_loading',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _savedGroup(const HostSavedGroupState.loading()),
    builder: (context) => HostSavedGroupScreen(
      organizerId: peopleOrganizer.id,
      audienceId: 'trivia',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_saved_group_error',
    routeIds: const <String>['hostSavedAudienceDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _savedGroup(
      HostSavedGroupState(status: HostSavedGroupStatus.error, error: _failure),
    ),
    builder: (context) => HostSavedGroupScreen(
      organizerId: peopleOrganizer.id,
      audienceId: 'trivia',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_automations_loading',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      const HostAutomationsState(status: HostAutomationsStatus.loading),
    ),
    builder: (context) =>
        HostAutomationsScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_automations_error',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      HostAutomationsState(
        status: HostAutomationsStatus.error,
        error: _failure,
      ),
    ),
    builder: (context) =>
        HostAutomationsScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_automations_empty',
    routeIds: const <String>['hostAudienceAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _automations(
      const HostAutomationsState(status: HostAutomationsStatus.ready),
    ),
    builder: (context) =>
        HostAutomationsScreen(organizerId: peopleOrganizer.id, now: peopleNow),
  ),
  ScreenCaptureEntry(
    id: 'host_form_loading',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() => Completer<HostFormEditorState>().future),
    builder: (context) =>
        HostFormScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_error',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => throw _failure),
    builder: (context) =>
        HostFormScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_preview_loading',
    routeIds: const <String>['hostFormPreviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() => Completer<HostFormEditorState>().future),
    builder: (context) =>
        HostFormPreviewScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_preview_error',
    routeIds: const <String>['hostFormPreviewScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _form(() async => throw _failure),
    builder: (context) =>
        HostFormPreviewScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_share_loading',
    routeIds: const <String>['hostFormShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formShare(const AsyncLoading()),
    builder: (context) =>
        HostFormShareScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_share_error',
    routeIds: const <String>['hostFormShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formShare(AsyncError(_failure, StackTrace.empty)),
    builder: (context) =>
        HostFormShareScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_automations_loading',
    routeIds: const <String>['hostFormAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formRules(
      () => Completer<HostFormAutomationsState>().future,
    ),
    builder: (context) =>
        HostFormAutomationsScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_automations_error',
    routeIds: const <String>['hostFormAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formRules(() async => throw _failure),
    builder: (context) =>
        HostFormAutomationsScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_form_automations_empty',
    routeIds: const <String>['hostFormAutomationsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _formRules(
      () async =>
          const HostFormAutomationsState(rules: [], runs: [], hasMore: false),
    ),
    builder: (context) =>
        HostFormAutomationsScreen(organizerId: _organizer.id, formId: _formId),
  ),
  ScreenCaptureEntry(
    id: 'host_response_loading',
    routeIds: const <String>['hostFormResponseDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _response(const AsyncLoading()),
    builder: (context) => HostResponseScreen(
      organizerId: _organizer.id,
      responseId: _responseKey.responseId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_response_error',
    routeIds: const <String>['hostFormResponseDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _response(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => HostResponseScreen(
      organizerId: _organizer.id,
      responseId: _responseKey.responseId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_application_loading',
    routeIds: const <String>['hostApplicationDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _application(const AsyncLoading()),
    builder: (context) => HostResponseScreen.application(
      organizerId: _organizer.id,
      applicationId: 'application-one',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_application_error',
    routeIds: const <String>['hostApplicationDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _application(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => HostResponseScreen.application(
      organizerId: _organizer.id,
      applicationId: 'application-one',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_door_loading',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(const DoorState.loading()),
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_door_error',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(
      DoorState(status: DoorStatus.error, error: _failure),
    ),
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_door_empty',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(
      DoorState(status: DoorStatus.content, event: doorEvent),
    ),
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_moments_loading',
    routeIds: const <String>['hostAppEventMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _moments(
      () => Completer<OrganizerMomentsState>().future.asStream(),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'The Long Monsoon Trivia Championship',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_moments_error',
    routeIds: const <String>['hostAppEventMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _moments(() => Stream.error(_failure)),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'The Long Monsoon Trivia Championship',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_moments_empty',
    routeIds: const <String>['hostAppEventMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _moments(
      () => Stream.value(const OrganizerMomentsState(moments: [])),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'The Long Monsoon Trivia Championship',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_start_loading',
    routeIds: const <String>['hostEventRehearsalStartScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rehearsalEntry(const AsyncLoading()),
    builder: (context) =>
        const HostEventRehearsalStartScreen(organizerId: 'capture-club'),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_start_error',
    routeIds: const <String>['hostEventRehearsalStartScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rehearsalEntry(AsyncError(_failure, StackTrace.empty)),
    builder: (context) =>
        const HostEventRehearsalStartScreen(organizerId: 'capture-club'),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_memberships_loading',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(
      () => Completer<HostMembershipsState>().future,
    ),
    builder: (context) =>
        OrganizerMembershipsScreen(organizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_memberships_error',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(() async => throw _failure),
    builder: (context) =>
        OrganizerMembershipsScreen(organizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_organizer_memberships_empty',
    routeIds: const <String>['hostOrganizerMembershipsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _memberships(() async => _noPlans),
    builder: (context) =>
        OrganizerMembershipsScreen(organizerId: organizerCaptureOrganizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_work_loading',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _assignments(const AsyncLoading()),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_work_error',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _assignments(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_work_empty',
    routeIds: const <String>['hostWorkScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _assignments(
      const AsyncData(
        HostWorkAssignments(
          assignments: [],
          shellEntry: HostWorkShellEntry.none,
        ),
      ),
    ),
    builder: (context) => hostStaffWorkCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_jobs_loading',
    routeIds: const <String>['hostWorkProgramScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(const AsyncLoading()),
    builder: (context) => hostStaffJobsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_jobs_error',
    routeIds: const <String>['hostWorkProgramScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffJobsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_jobs_empty',
    routeIds: const <String>['hostWorkProgramScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(AsyncData(_live(_noDuties()))),
    builder: (context) => hostStaffJobsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_arrivals_loading',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _arrivals(const AsyncLoading()),
    builder: (context) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_arrivals_error',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _arrivals(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_arrivals_empty',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _arrivals(AsyncData(_live(_noArrivals))),
    builder: (context) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_dispatch_loading',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _dispatch(const AsyncLoading(), const AsyncLoading()),
    builder: (context) => hostStaffDispatchCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_dispatch_error',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _dispatch(
      AsyncError(_failure, StackTrace.empty),
      AsyncError(_failure, StackTrace.empty),
    ),
    builder: (context) => hostStaffDispatchCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_dispatch_empty',
    routeIds: const <String>['hostWorkDispatchScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _dispatch(
      AsyncData(_live(_noCars)),
      AsyncData(_live(_noArrivals)),
    ),
    builder: (context) => hostStaffDispatchCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_hotel_desk_loading',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotel(const AsyncLoading()),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_hotel_desk_error',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotel(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_hotel_desk_empty',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotel(AsyncData(_noInbound)),
    builder: (context) => hostStaffHotelDeskCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_loading',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _functionDoor(const AsyncLoading()),
    builder: (context) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_error',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _functionDoor(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_empty',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _functionDoor(AsyncData(_live(_nobodyListed()))),
    builder: (context) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_lead_loading',
    routeIds: const <String>['hostWorkNowScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(const AsyncLoading()),
    builder: (context) => hostStaffLeadCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_lead_error',
    routeIds: const <String>['hostWorkNowScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffLeadCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_lead_empty',
    routeIds: const <String>['hostWorkNowScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _access(
      AsyncData(_live(staffAccess(functions: const []))),
    ),
    builder: (context) => hostStaffLeadCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_alerts_loading',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attention(const AsyncLoading()),
    builder: (context) => hostStaffAlertsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_alerts_error',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attention(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => hostStaffAlertsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_alerts_empty',
    routeIds: const <String>['hostWorkAttentionScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attention(AsyncData(_live(_allQuiet))),
    builder: (context) => hostStaffAlertsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_trips_loading',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _trips(),
    builder: (context) =>
        const HostProgramTripsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_trips_error',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _trips(error: _failure),
    builder: (context) =>
        const HostProgramTripsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_trips_empty',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _trips(
      trips: const ProgramTripList(
        programId: plannerProgramId,
        accessExpiresAt: null,
        trips: [],
      ),
    ),
    builder: (context) =>
        const HostProgramTripsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_home_loading',
    routeIds: const <String>['hostProgramsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _programs(const AsyncLoading()),
    builder: (context) =>
        const HostProgramsHomeScreen(organizerId: plannerOrganizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_home_error',
    routeIds: const <String>['hostProgramsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _programs(AsyncError(_failure, StackTrace.empty)),
    builder: (context) =>
        const HostProgramsHomeScreen(organizerId: plannerOrganizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_home_empty',
    routeIds: const <String>['hostProgramsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _programs(const AsyncData([])),
    builder: (context) =>
        const HostProgramsHomeScreen(organizerId: plannerOrganizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) => const HostProgramScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) => const HostProgramScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_newProgram),
    builder: (context) => const HostProgramScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_loading',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_error',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_empty',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_newProgram),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_loading',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rooms(
      HostProgramRoomsState(program: plannerState, hotelId: 'haveli'),
    ),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_error',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rooms(
      HostProgramRoomsState(
        program: plannerState,
        hotelId: 'haveli',
        error: _failure,
      ),
    ),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_empty',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rooms(
      HostProgramRoomsState(program: _newProgram, hotelId: null),
    ),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_practice_console_loading',
    routeIds: const <String>['hostEventRehearsalPracticeScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(const AsyncLoading()),
    builder: (context) => const HostRehearsalPracticeScreen(
      organizerId: 'capture-club',
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_practice_console_error',
    routeIds: const <String>['hostEventRehearsalPracticeScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(AsyncError(_failure, StackTrace.empty)),
    builder: (context) => const HostRehearsalPracticeScreen(
      organizerId: 'capture-club',
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_practice_tools_loading',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(const AsyncLoading()),
    builder: (context) => const HostRehearsalPracticeToolsScreen(
      organizerId: 'capture-club',
      sessionId: 'capture-rehearsal',
    ),
  ),
];
