// Empty, loading and failed states of the Host program planner: each entry
// draws the route's own screen, or the sheet it opens, with one read still
// waiting, refused, or answered with nothing.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_screen.dart';
import 'package:catch_host_app/programs/planner/inbox/program_inbox_screen.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_screen.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_create_screen.dart';
import 'package:catch_host_app/programs/planner/program_details_screen.dart';
import 'package:catch_host_app/programs/planner/program_function_screen.dart';
import 'package:catch_host_app/programs/planner/program_household_screen.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_screen.dart';
import 'package:catch_host_app/programs/planner/program_live_board_screen.dart';
import 'package:catch_host_app/programs/planner/program_messages_screen.dart';
import 'package:catch_host_app/programs/planner/program_photos_screen.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_screen.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_screen.dart';
import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_setup_screen.dart';
import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/program_share_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_team_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/planner/widgets/program_household_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_replies_sheet.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_test_support/programs/program_lodging_test_fixtures.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/planner_storage_fixtures.dart';
import '../../support/programs/planner_whatsapp_fixtures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';

final _failure = StateError('The read was refused');

AsyncValue<T> _refused<T>() => AsyncError<T>(_failure, StackTrace.empty);

ProgramReadView<T> _live<T>(T value) =>
    (value: value, snapshotAt: null, snapshotExpiresAt: null);

// ---- What each screen reads -----------------------------------------------

List<Object> _base([HostProgramState? program]) => [
  appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
  uidProvider.overrideWithValue(const AsyncData<String?>('meher')),
  hostProgramControllerProvider(
    plannerProgramId,
  ).overrideWithValue(program ?? plannerState),
];

/// The program, and the one [read] a screen makes beside it.
List<Object> _with(Object read) => [..._base(), read];

/// The program's own page, with every read it makes answered but [groups].
List<Object> _program(
  HostProgramState state, {
  AsyncValue<List<ProgramGuestGroupRow>> groups = const AsyncData([]),
}) => [
  ..._base(state),
  programWorkEntryProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(AsyncData(_live(staffAccess()))),
  programGuestGroupListProvider(plannerProgramId).overrideWithValue(groups),
  programHouseholdListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
  programPlannedMessagesProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData(ProgramPlannedMessages(messages: []))),
];

List<Object> _team({HostProgramTeam? value, Object? error}) => [
  ..._base(),
  hostProgramTeamControllerProvider(plannerProgramId).overrideWithValue(
    HostProgramReport(program: plannerState, value: value, error: error),
  ),
];

List<Object> _travel(HostProgramTravelState state) => [
  ..._base(state.program),
  hostProgramTravelControllerProvider(
    plannerProgramId,
  ).overrideWithValue(state),
];

List<Object> _trips(ProgramTripList trips) => [
  ..._base(),
  hostProgramTripsControllerProvider(
    plannerProgramId,
  ).overrideWithValue(HostProgramReport(program: plannerState, value: trips)),
];

/// Someone who runs the program, so what they can add is offered.
List<Object> _rooms(HostProgramRoomsState state) => [
  ..._base(state.program),
  programAccessStateProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData(_manager)),
  programGuestGroupListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
  hostProgramRoomsControllerProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(state),
];

List<Object> _lodging(FakeLodgingRepository repository) => [
  uidProvider.overrideWithValue(const AsyncData<String?>('actor')),
  programReadSnapshotStoreProvider.overrideWithValue(emptyProgramSnapshots()),
  programLodgingRepositoryProvider.overrideWithValue(repository),
];

List<Object> _messages(AsyncValue<ProgramPlannedMessages> messages) => _with(
  programPlannedMessagesProvider(plannerProgramId).overrideWithValue(messages),
);

List<Object> _photos(
  AsyncValue<ProgramReadView<ProgramPhotos>> photos, {
  AsyncValue<ProgramReadView<ProgramPhotos>>? album,
  HostProgramState? program,
}) => [
  ..._base(program),
  programPhotosViewProvider(plannerProgramId, null).overrideWithValue(photos),
  if (album != null)
    programPhotosViewProvider(
      plannerProgramId,
      'wedding',
    ).overrideWithValue(album),
];

List<Object> _inbox(
  AsyncValue<ProgramReadView<ProgramWhatsappInbox>> inbox, {
  AsyncValue<ProgramReadView<ProgramWhatsappInbox>>? handled,
  AsyncValue<ProgramReadView<ProgramWhatsappThread>>? thread,
}) => [
  ..._base(),
  programWhatsappInboxProvider(
    plannerProgramId,
    ProgramWhatsappFilter.needsYou,
  ).overrideWithValue(inbox),
  if (handled != null)
    programWhatsappInboxProvider(
      plannerProgramId,
      ProgramWhatsappFilter.handled,
    ).overrideWithValue(handled),
  if (thread != null)
    programWhatsappThreadProvider(
      plannerProgramId,
      plannerWhatsappThread.summary.threadId,
    ).overrideWithValue(thread),
  programCannedRepliesProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData(_live(plannerCannedReplies))),
];

List<Object> _account(AsyncValue<String?> uid) => [
  appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
  uidProvider.overrideWithValue(uid),
];

// ---- What the reads answer ------------------------------------------------

final _manager = ProgramAccessState(
  programId: plannerProgramId,
  view: ProgramAccessView(
    programId: plannerProgramId,
    uid: 'meher',
    role: ProgramActorRole.manager,
    isActive: true,
    activeFrom: DateTime(2026),
    expiresAt: null,
    revision: 1,
  ),
  epoch: 1,
  evaluatedAt: plannerNow,
  liveKeys: const {},
  denial: null,
);

/// A program just made: no functions, hotels, pickup points or guests yet.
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

/// The program read, its guest list not.
HostProgramState _withoutGuests({Object? error}) => HostProgramState(
  status: HostProgramStatus.ready,
  detail: plannerDetail,
  error: error,
);

/// One guest in no household and with no family name to suggest one.
final _looseGuests = HostProgramState(
  status: HostProgramStatus.ready,
  detail: plannerDetail,
  guests: const ProgramGuestListPage(
    programId: plannerProgramId,
    groups: [],
    households: [],
    functionGuests: [],
    guests: [
      ProgramGuestRow(
        guestId: 'meera',
        displayName: 'Meera Iyer',
        groupIds: [],
        invitationStatus: 'notInvited',
        rsvpStatus: 'pending',
        revision: 1,
      ),
    ],
  ),
);

/// Every invited guest has answered, so No reply holds nobody.
final _everyoneReplied = HostProgramState(
  status: HostProgramStatus.ready,
  detail: plannerDetail,
  guests: ProgramGuestListPage(
    programId: plannerProgramId,
    groups: plannerGuests.groups,
    households: plannerGuests.households,
    guests: plannerGuests.guests,
    functionGuests: [
      for (final guest in plannerGuests.guests)
        for (final function in plannerFunctions)
          ProgramFunctionGuestRow(
            guestId: guest.guestId,
            functionId: function.functionId,
            invited: true,
            rsvpStatus: 'attending',
            attendanceStatus: 'unknown',
          ),
    ],
  ),
);

/// Travel read in full, and nobody has any yet.
HostProgramTravelState _newTravel(HostProgramState program) =>
    HostProgramTravelState(
      program: program,
      roster: ProgramArrivalsRoster(
        programId: plannerProgramId,
        accessExpiresAt: null,
        pickupPointId: null,
        generatedAt: plannerNow,
        vehicleClasses: const [],
        rows: const [],
      ),
      departures: const [],
      vendors: const [],
      plan: ProgramTransportPlan(
        programId: plannerProgramId,
        accessExpiresAt: null,
        pickupPointId: null,
        generatedAt: plannerNow,
        groups: const [],
        unassigned: const [],
      ),
      trips: const ProgramTripList(
        programId: plannerProgramId,
        accessExpiresAt: null,
        trips: [],
      ),
    );

final _tripsArrived = ProgramTripList(
  programId: plannerProgramId,
  accessExpiresAt: null,
  trips: [
    for (final trip in plannerTrips.trips)
      if (trip.status == TransportTripStatus.arrived) trip,
  ],
);

final _counts = <Object>[
  ..._base(),
  hostProgramShareControllerProvider(plannerProgramId).overrideWithValue(
    HostProgramShareState(
      access: staffAccess(),
      counts: ProgramStakeholderCounts(
        programId: plannerProgramId,
        serverTime: plannerNow,
        accessExpiresAt: null,
        guestCount: 240,
        householdCount: 92,
        functions: const [
          ProgramFunctionCounts(
            functionId: staffSangeetId,
            status: ProgramFunctionStatus.scheduled,
            invitedCount: 240,
            rsvpPending: 0,
            rsvpAttending: 212,
            rsvpDeclined: 28,
            rsvpMaybe: 0,
            expectedHeads: 212,
            checkedInHeads: 0,
            noShowCount: 0,
          ),
        ],
        hotels: const [],
      ),
    ),
  ),
];

/// A bill whose lines all match, for every trip on record.
final _cleanBill = () {
  final bill = plannerVendorBillData['bill']! as Map<String, Object?>;
  final lines = bill['lines']! as List<Object?>;
  return ProgramVendorBillView.fromCallableData({
    ...plannerVendorBillData,
    'bill': {
      ...bill,
      'lines': [
        for (final line in lines)
          if ((line! as Map<Object?, Object?>)['check'] == 'matches') line,
      ],
      'totals': {
        'billedMinor': 580000,
        'recordedMinor': 580000,
        'questionMinor': 0,
        'billedTrips': 3,
        'recordedTrips': 3,
        'unbilledTrips': 0,
      },
    },
    'recordedTrips': 3,
    'recordedMinor': 580000,
    'unbilled': const <Object?>[],
  });
}();

/// A hotel with no guest waiting: no rooms [held], or everyone placed.
HostProgramRoomsState _roomsWith({bool held = false}) {
  final full = plannerRooms.rooms!;
  return HostProgramRoomsState(
    program: plannerState,
    hotelId: full.hotelId,
    rooms: ProgramHotelRooms(
      programId: full.programId,
      hotelId: full.hotelId,
      hotelName: full.hotelName,
      accessExpiresAt: null,
      generatedAt: full.generatedAt,
      roomBlocks: held ? full.roomBlocks : const [],
      stays: held ? full.stays : const [],
      unplacedGuests: const [],
    ),
  );
}

/// The stay planner with nobody sharing, and no rooms either without [rooms].
ProgramLodgingReview _nobodySharing({bool rooms = true}) {
  final json = lodgingReviewJson();
  final proposal = json['proposal']! as Map<String, Object?>;
  final context = json['context']! as Map<String, Object?>;
  final snapshot = context['snapshot']! as Map<String, Object?>;
  proposal['placements'] = <Object?>[];
  snapshot['parties'] = <Object?>[];
  snapshot['published'] = <Object?>[];
  if (!rooms) {
    snapshot['rooms'] = <Object?>[];
    snapshot['inventory'] = <Object?>[];
    (context['configuration']! as Map<String, Object?>)['labels'] = <Object?>[];
  }
  return ProgramLodgingReview.fromCallableData(json);
}

/// The Wedding album before its first photo, or a program with no album.
ProgramPhotos _albums({required bool any}) => ProgramPhotos(
  programId: plannerProgramId,
  functionId: any ? 'wedding' : null,
  coverUrl: null,
  albums: any ? plannerPhotos.albums : const [],
  photos: const [],
);

ProgramLiveBoard _board({int expected = 0, bool on = false}) {
  final sangeet = ProgramLiveFunction(
    functionId: 'sangeet',
    name: 'Sangeet',
    venueName: 'Durbar hall, Lakeview Haveli',
    startsAt: DateTime(2026, 12, 12, 20),
    endsAt: DateTime(2026, 12, 12, 23, 30),
    expectedCount: 266,
    checkedInCount: 184,
    phase: ProgramLivePhase.now,
  );
  return ProgramLiveBoard(
    programId: plannerProgramId,
    generatedAt: staffNightNow,
    now: on ? sangeet : null,
    tonight: [if (on) sangeet],
    expected: expected,
    atCurb: 0,
    disrupted: 0,
    alerts: const [],
    truncated: false,
  );
}

final _quietInbox = ProgramWhatsappInbox(
  programId: plannerProgramId,
  filter: ProgramWhatsappFilter.needsYou,
  needsYou: 0,
  handled: 0,
  all: 0,
  threads: const [],
  sender: plannerWhatsappInbox.sender,
);

/// [rows] accepted IDs; with none, nobody is staying at a hotel yet.
ProgramIdTracker _ids({required int rows}) {
  final accepted = [
    for (final row in plannerIdTrackerData['rows']! as List<Object?>)
      if ((row! as Map<Object?, Object?>)['status'] == 'accepted') row,
  ];
  return ProgramIdTracker.fromCallableData({
    ...plannerIdTrackerData,
    'counts': {
      'staying': rows,
      'idsIn': rows,
      'toCheck': 0,
      'missing': 0,
      'passports': 0,
    },
    'hotels': [
      if (rows > 0)
        {'hotelId': 'haveli', 'name': 'Lakeview Haveli', 'staying': rows},
    ],
    'rows': [if (rows > 0) ...accepted],
  });
}

final _assistantAlone = ProgramAssistantSettings(
  programId: plannerAssistantSettings.programId,
  enabled: plannerAssistantSettings.enabled,
  languages: plannerAssistantSettings.languages,
  replyWithin: plannerAssistantSettings.replyWithin,
  escalationStaffUids: const [],
  neverDoes: plannerAssistantSettings.neverDoes,
  tone: plannerAssistantSettings.tone,
  dailyTokenBudget: plannerAssistantSettings.dailyTokenBudget,
  answerTopics: plannerAssistantSettings.answerTopics,
  attachmentReads: plannerAssistantSettings.attachmentReads,
  revision: plannerAssistantSettings.revision,
  usesDefaults: plannerAssistantSettings.usesDefaults,
  sender: plannerAssistantSettings.sender,
  staff: const [],
);

// ---- Getting to the part to look at ---------------------------------------

/// Brings [part] into view. Outlines keep moving, so this never waits for
/// the page to come to rest.
Future<void> _show(WidgetTester tester, Finder part) async {
  await tester.ensureVisible(part);
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

Future<void> _openHouseholds(WidgetTester tester) async {
  await tester.tap(find.textContaining('Households'));
  await pumpFeatureUi(tester);
}

Future<void> _search(WidgetTester tester, String key) async {
  final field = find.descendant(
    of: find.byKey(ValueKey<String>(key)),
    matching: find.byType(EditableText),
  );
  await tester.enterText(field, 'Zz');
  await pumpFeatureUi(tester);
}

Future<void> _tripsNeedLook(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(CatchChip),
      matching: find.textContaining('Need a look'),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _openAlbumLoading(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('host-photo-album-wedding')),
  );
  await pumpUntilFound(tester, find.byType(CatchSkeleton));
}

Future<void> _openHandledLoading(WidgetTester tester) async {
  await tester.tap(find.text('Handled 31'));
  await pumpUntilFound(tester, find.byType(CatchSkeleton));
}

final programsStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_programme_guest_list_failed',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_withoutGuests(error: _failure)),
    builder: (context) => const HostProgramScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_desktop_empty',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _program(_newProgram),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_desktop_loading',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_desktop_error',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_households_empty',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_looseGuests),
    drive: (tester) => _openHouseholds(tester),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_guests_no_match',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_everyoneReplied),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
      filter: HostProgramGuestFilter.noReply,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_groups_empty',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(plannerState),
    drive: (tester) => _show(tester, find.text('Groups')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_groups_loading',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(plannerState, groups: const AsyncLoading()),
    drive: (tester) => _show(tester, find.text('Groups')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_groups_error',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(plannerState, groups: _refused()),
    drive: (tester) => _show(tester, find.text('Groups')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.guests,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_household_gone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(plannerState),
    builder: (context) => const HostProgramHouseholdScreen(
      programId: plannerProgramId,
      householdId: 'gone',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_household_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) => const HostProgramHouseholdScreen(
      programId: plannerProgramId,
      householdId: 'mehra',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_household_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) => const HostProgramHouseholdScreen(
      programId: plannerProgramId,
      householdId: 'mehra',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_function_gone',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(plannerState),
    builder: (context) => const HostProgramFunctionScreen(
      programId: plannerProgramId,
      functionId: 'gone',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_function_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) => const HostProgramFunctionScreen(
      programId: plannerProgramId,
      functionId: 'sangeet',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_function_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) => const HostProgramFunctionScreen(
      programId: plannerProgramId,
      functionId: 'sangeet',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_household_sheet_nobody',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => HostProgramHouseholdSheet(
      guests: const [],
      households: const [],
      onAddGuests: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_household_sheet_no_match',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    drive: (tester) => _search(tester, 'host-program-household-search'),
    builder: (context) => HostProgramHouseholdSheet(
      guests: plannerGuests.guests,
      households: plannerGuests.households,
      onAddGuests: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_journey_nobody',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramJourneySheet(
          firstDay: plannerProgram.startsAt,
          pickupPoints: plannerPickups,
          hotels: plannerHotels,
          onAddGuests: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_journey_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramJourneySheet(
          firstDay: plannerProgram.startsAt,
          pickupPoints: plannerPickups,
          hotels: plannerHotels,
          guests: null,
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_journey_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramJourneySheet(
          firstDay: plannerProgram.startsAt,
          pickupPoints: plannerPickups,
          hotels: plannerHotels,
          guests: null,
          guestsError: _failure,
          onRetryGuests: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_journey_no_match',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    drive: (tester) => _search(tester, 'host-program-journey-search'),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramJourneySheet(
          firstDay: plannerProgram.startsAt,
          pickupPoints: plannerPickups,
          hotels: plannerHotels,
          guests: plannerGuests.guests,
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_counts_all_replied',
    routeIds: const <String>['hostWorkCountsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _counts,
    drive: (tester) => _show(tester, find.text('Everyone has replied')),
    builder: (context) =>
        const HostProgramShareScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_team_empty',
    routeIds: const <String>['hostProgramTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _team(
      value: const (
        staff: ProgramStaffList(programId: plannerProgramId, members: []),
        invites: [],
      ),
    ),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.team,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_team_loading',
    routeIds: const <String>['hostProgramTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _team(),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.team,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_team_error',
    routeIds: const <String>['hostProgramTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _team(error: _failure),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.team,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_team_invites_error',
    routeIds: const <String>['hostProgramTeamScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _team(value: (staff: plannerStaff, invites: null)),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.team,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(_newTravel(_newProgram)),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_empty_lower',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(_newTravel(_newProgram)),
    drive: (tester) => _show(tester, find.text('Car companies')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_no_departures',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(_newTravel(plannerState)),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(HostProgramTravelState(program: plannerState)),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(
      HostProgramTravelState(program: plannerState, error: _failure),
    ),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_parts_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(
      HostProgramTravelState(
        program: plannerState,
        roster: plannerTravel.roster,
        trips: plannerTravel.trips,
      ),
    ),
    drive: (tester) => _show(tester, find.text('Departures by day')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_parts_loading_lower',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(
      HostProgramTravelState(
        program: plannerState,
        roster: plannerTravel.roster,
        trips: plannerTravel.trips,
      ),
    ),
    drive: (tester) => _show(tester, find.text('Car companies')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_parts_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(
      HostProgramTravelState(
        program: plannerState,
        roster: plannerTravel.roster,
        trips: plannerTravel.trips,
        departuresError: _failure,
        vendorsError: _failure,
        planError: _failure,
      ),
    ),
    drive: (tester) => _show(tester, find.text('Departures by day')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_travel_parts_error_lower',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _travel(
      HostProgramTravelState(
        program: plannerState,
        roster: plannerTravel.roster,
        trips: plannerTravel.trips,
        departuresError: _failure,
        vendorsError: _failure,
        planError: _failure,
      ),
    ),
    drive: (tester) => _show(tester, find.text('Car companies')),
    builder: (context) => const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.travel,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_trips_no_match',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _trips(_tripsArrived),
    drive: _tripsNeedLook,
    builder: (context) =>
        const HostProgramTripsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_trips_desktop_empty',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _trips(
      const ProgramTripList(
        programId: plannerProgramId,
        accessExpiresAt: null,
        trips: [],
      ),
    ),
    builder: (context) =>
        const HostProgramTripsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_reconcile_all_match',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorBillViewProvider(
        plannerProgramId,
        'shree',
      ).overrideWithValue(AsyncData(_live(_cleanBill))),
    ),
    drive: (tester) => _show(tester, find.text('Every trip is on the bill')),
    builder: (context) => const HostProgramReconcileScreen(
      programId: plannerProgramId,
      vendorId: 'shree',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_reconcile_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorBillViewProvider(
        plannerProgramId,
        'shree',
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) => const HostProgramReconcileScreen(
      programId: plannerProgramId,
      vendorId: 'shree',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_reconcile_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorBillViewProvider(
        plannerProgramId,
        'shree',
      ).overrideWithValue(_refused()),
    ),
    builder: (context) => const HostProgramReconcileScreen(
      programId: plannerProgramId,
      vendorId: 'shree',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_no_hotel',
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
    id: 'host_programme_rooms_none_held',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rooms(_roomsWith()),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_none_held_desktop',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _rooms(_roomsWith()),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_everyone_placed',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rooms(_roomsWith(held: true)),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_loading_desktop',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _rooms(
      HostProgramRoomsState(program: plannerState, hotelId: 'haveli'),
    ),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_rooms_error_desktop',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.auditDesktop,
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
    id: 'host_programme_rooms_empty_desktop',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _rooms(
      HostProgramRoomsState(program: _newProgram, hotelId: null),
    ),
    builder: (context) =>
        const HostProgramRoomsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_empty',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lodging(FakeLodgingRepository()..hasSetup = false),
    builder: (context) => const HostProgramLodgingScreen(programId: 'program'),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_loading',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lodging(
      FakeLodgingRepository()
        ..pendingPreview = Completer<ProgramLodgingReview>().future,
    ),
    builder: (context) => const HostProgramLodgingScreen(programId: 'program'),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_error',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lodging(
      FakeLodgingRepository()..previewFailure = _failure,
    ),
    builder: (context) => const HostProgramLodgingScreen(programId: 'program'),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_no_parties',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lodging(
      FakeLodgingRepository()..current = _nobodySharing(),
    ),
    drive: (tester) => _show(tester, find.text('Nobody is sharing yet')),
    builder: (context) => const HostProgramLodgingScreen(programId: 'program'),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_lodging_floor_empty',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lodging(
      FakeLodgingRepository()..current = _nobodySharing(rooms: false),
    ),
    drive: (tester) => _tapKey(tester, 'host-programme-lodging-board'),
    builder: (context) => const HostProgramLodgingScreen(programId: 'program'),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_vendors_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorsStreamProvider(
        plannerProgramId,
      ).overrideWithValue(const AsyncData([])),
    ),
    builder: (context) => const HostProgramSetupScreen(
      programId: plannerProgramId,
      kind: HostProgramSetupKind.vendor,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_vendors_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorsStreamProvider(
        plannerProgramId,
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) => const HostProgramSetupScreen(
      programId: plannerProgramId,
      kind: HostProgramSetupKind.vendor,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_vendors_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programVendorsStreamProvider(
        plannerProgramId,
      ).overrideWithValue(_refused()),
    ),
    builder: (context) => const HostProgramSetupScreen(
      programId: plannerProgramId,
      kind: HostProgramSetupKind.vendor,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_messages_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(
      const AsyncData(ProgramPlannedMessages(messages: [])),
    ),
    builder: (context) =>
        const HostProgramMessagesScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_messages_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(const AsyncLoading()),
    builder: (context) =>
        const HostProgramMessagesScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_messages_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _messages(_refused()),
    builder: (context) =>
        const HostProgramMessagesScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_saved_replies_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramSavedRepliesSheet(
          replies: const [],
          onOpen: (_) {},
          onNew: (_) {},
          onRetry: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_saved_replies_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramSavedRepliesSheet(
          replies: null,
          onOpen: (_) {},
          onNew: (_) {},
          onRetry: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_saved_replies_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _base(),
    builder: (context) => CatchScreen.fixed(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: HostProgramSavedRepliesSheet(
          replies: null,
          error: _failure,
          onOpen: (_) {},
          onNew: (_) {},
          onRetry: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_no_functions',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(
      AsyncData(_live(_albums(any: false))),
      program: _newProgram,
    ),
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(const AsyncLoading()),
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(_refused()),
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_album_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(
      AsyncData(_live(plannerPhotos)),
      album: AsyncData(_live(_albums(any: true))),
    ),
    drive: (tester) => _tapKey(tester, 'host-photo-album-wedding'),
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_album_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(
      AsyncData(_live(plannerPhotos)),
      album: const AsyncLoading(),
    ),
    drive: _openAlbumLoading,
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_photos_album_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _photos(
      AsyncData(_live(plannerPhotos)),
      album: _refused(),
    ),
    drive: (tester) => _tapKey(tester, 'host-photo-album-wedding'),
    builder: (context) =>
        const HostProgramPhotosScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_live_quiet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programLiveBoardViewProvider(
        plannerProgramId,
      ).overrideWithValue(AsyncData(_live(_board()))),
    ),
    builder: (context) =>
        const HostProgramLiveBoardScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_live_travel_only',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programLiveBoardViewProvider(
        plannerProgramId,
      ).overrideWithValue(AsyncData(_live(_board(expected: 12)))),
    ),
    builder: (context) =>
        const HostProgramLiveBoardScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_live_all_clear',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programLiveBoardViewProvider(
        plannerProgramId,
      ).overrideWithValue(AsyncData(_live(_board(expected: 12, on: true)))),
    ),
    drive: (tester) => _show(tester, find.text('Nothing needs you right now')),
    builder: (context) =>
        const HostProgramLiveBoardScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_live_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programLiveBoardViewProvider(
        plannerProgramId,
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) =>
        const HostProgramLiveBoardScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_live_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programLiveBoardViewProvider(
        plannerProgramId,
      ).overrideWithValue(_refused()),
    ),
    builder: (context) =>
        const HostProgramLiveBoardScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_empty',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(AsyncData(_live(_quietInbox))),
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(const AsyncLoading()),
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(_refused()),
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_empty_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _inbox(AsyncData(_live(_quietInbox))),
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_desktop_unpicked',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _inbox(AsyncData(_live(plannerWhatsappInbox))),
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_tab_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(
      AsyncData(_live(plannerWhatsappInbox)),
      handled: const AsyncLoading(),
    ),
    drive: _openHandledLoading,
    builder: (context) =>
        const HostProgramInboxScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_thread_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(
      AsyncData(_live(plannerWhatsappInbox)),
      thread: const AsyncLoading(),
    ),
    builder: (context) => HostProgramInboxScreen(
      programId: plannerProgramId,
      initialThreadId: plannerWhatsappThread.summary.threadId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_thread_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _inbox(
      AsyncData(_live(plannerWhatsappInbox)),
      thread: _refused(),
    ),
    builder: (context) => HostProgramInboxScreen(
      programId: plannerProgramId,
      initialThreadId: plannerWhatsappThread.summary.threadId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_inbox_thread_loading_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _inbox(
      AsyncData(_live(plannerWhatsappInbox)),
      thread: const AsyncLoading(),
    ),
    builder: (context) => HostProgramInboxScreen(
      programId: plannerProgramId,
      initialThreadId: plannerWhatsappThread.summary.threadId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_nobody_staying',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(AsyncData(_ids(rows: 0))),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_tab_clear',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(AsyncData(_ids(rows: 1))),
    ),
    drive: (tester) => _tapKey(tester, 'host-programme-ids-toCheck'),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(_refused()),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_loading_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_error_desktop',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(_refused()),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_ids_desktop_unpicked',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(AsyncData(plannerIdTracker)),
    ),
    builder: (context) =>
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_id_not_accepted',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programIdTrackerProvider(
        plannerProgramId,
        null,
      ).overrideWithValue(AsyncData(plannerIdTracker)),
    ),
    drive: (tester) =>
        _show(tester, find.text('The hotel sees it once you accept it')),
    builder: (context) => const HostProgramIdTrackerScreen(
      programId: plannerProgramId,
      initialGuestId: 'kamla',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_assistant_nobody',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programAssistantSettingsProvider(
        plannerProgramId,
      ).overrideWithValue(AsyncData(_live(_assistantAlone))),
    ),
    drive: (tester) => _show(tester, find.text('Nobody to pass messages to')),
    builder: (context) =>
        const HostProgramAssistantScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_assistant_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programAssistantSettingsProvider(
        plannerProgramId,
      ).overrideWithValue(const AsyncLoading()),
    ),
    builder: (context) =>
        const HostProgramAssistantScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_assistant_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _with(
      programAssistantSettingsProvider(
        plannerProgramId,
      ).overrideWithValue(_refused()),
    ),
    builder: (context) =>
        const HostProgramAssistantScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_details_loading',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(const HostProgramState.loading()),
    builder: (context) =>
        const HostProgramDetailsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_details_error',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _program(_refusedProgram),
    builder: (context) =>
        const HostProgramDetailsScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_create_loading',
    routeIds: const <String>['hostCreateProgramScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _account(const AsyncLoading()),
    builder: (context) =>
        const HostProgramCreateScreen(organizerId: plannerOrganizerId),
  ),
  ScreenCaptureEntry(
    id: 'host_programme_create_error',
    routeIds: const <String>['hostCreateProgramScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _account(_refused()),
    builder: (context) =>
        const HostProgramCreateScreen(organizerId: plannerOrganizerId),
  ),
];
