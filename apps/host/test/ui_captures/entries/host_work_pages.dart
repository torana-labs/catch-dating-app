// The staff pages of a work grant and the planner pages beside them: rooms,
// guests, contact and file import, attendance, counts, moments and one event's
// door. Each capture draws the route's own screen.

import 'dart:async';
import 'dart:convert';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/host_roster_file_service.dart';
import 'package:catch_audience/domain/host_roster_import.dart';
import 'package:catch_events/domain/organizer_moment.dart';
import 'package:catch_host_app/events/moments/organizer_moments_controller.dart';
import 'package:catch_host_app/events/moments/organizer_moments_screen.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_route_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_route_state.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_screen.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_person_sheet.dart';
import 'package:catch_host_app/programs/planner/program_attendance_screen.dart';
import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_share_screen.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_household_sheet.dart';
import 'package:catch_host_app/programs/program_hotel_rooms_screen.dart';
import 'package:catch_host_app/programs/staff/staff_event_screen.dart';
import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/data/phone_import_adapter.dart';
import 'package:catch_programmes/data/phone_import_retry_store.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../shared/door_capture.dart';

const _uid = 'pooja';

List<Object> _staff() => [
  ...hostShellCaptureOverrides(_uid),
  uidProvider.overrideWithValue(const AsyncData<String?>(_uid)),
];

/// When the staff pages' access ends: far past any clock a capture runs on.
/// Phone import reads the real clock and leaves when access has ended.
final _accessEnds = DateTime(2126);

ProgramWorkAccess _access(ProgramStaffDuty duty) => ProgramWorkAccess(
  programId: staffProgramId,
  organizerId: 'meher-shah',
  title: 'Aditi and Kabir’s wedding',
  kind: ProgramKind.wedding,
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  actorRole: ProgramActorRole.staff,
  duties: [
    ProgramDutyAssignment(
      duty: duty,
      pickupPointIds: const {},
      hotelIds: const {},
      functionIds: const {},
      expiresAt: _accessEnds,
    ),
  ],
  grantExpiresAt: _accessEnds,
  capabilities: const {},
  pickupPoints: const [],
  hotels: const [
    ProgramHotel(hotelId: staffHotelId, name: 'Lakeview Haveli'),
    ProgramHotel(hotelId: 'lakeshore', name: 'Lakeshore Palace'),
  ],
  functions: staffFunctions,
  vehicleClasses: const [],
);

// ---- Rooms ----------------------------------------------------------------

/// The board in full, with two guests still to place; or nothing routed yet.
ProgramHotelRooms _rooms({required bool any}) {
  final full = staffRooms();
  return ProgramHotelRooms(
    programId: full.programId,
    hotelId: full.hotelId,
    hotelName: full.hotelName,
    accessExpiresAt: full.accessExpiresAt,
    generatedAt: full.generatedAt,
    roomBlocks: any ? full.roomBlocks : const [],
    stays: any ? full.stays : const [],
    unplacedGuests: [
      if (any) ...const [
        ProgramUnplacedGuest(
          guestId: 'subramaniam',
          displayName: 'Lakshmi Venkataraman Subramaniam',
          suggestedRoomBlockId: 'block',
        ),
        ProgramUnplacedGuest(
          guestId: 'merchant',
          displayName: 'Zoya Merchant',
          suggestedRoomBlockId: null,
        ),
      ],
    ],
  );
}

List<Object> _hotelRooms(AsyncValue<ProgramHotelRooms> rooms) => [
  ..._staff(),
  programHotelRoomsProvider(
    staffProgramId,
    staffHotelId,
  ).overrideWithValue(rooms),
];

// ---- Guests ---------------------------------------------------------------

final _coordinatorAccess = programWorkEntryProvider(staffProgramId, null)
    .overrideWithValue(
      AsyncData((
        value: _access(ProgramStaffDuty.programCoordinator),
        snapshotAt: null,
        snapshotExpiresAt: null,
      )),
    );

List<Object> _guests(AsyncValue<ProgramGuestListPage> page) => [
  ..._staff(),
  _coordinatorAccess,
  programGuestListProvider(staffProgramId).overrideWithValue(page),
  programGuestGroupListProvider(
    staffProgramId,
  ).overrideWithValue(AsyncData(page.value?.groups ?? const [])),
  programHouseholdListProvider(
    staffProgramId,
  ).overrideWithValue(AsyncData(page.value?.households ?? const [])),
];

// ---- Contacts from the phone ----------------------------------------------

class _PickedContacts implements PhoneContactPicker {
  const _PickedContacts();

  @override
  Future<PhoneContactPickerResult> pickContacts() async =>
      PhoneContactPickerResult(PhoneContactPickerStatus.selected, [
        for (final (index, name) in const [
          'Lakshmi Venkataraman Subramaniam',
          'Asha Shah',
          'Ravi Rao',
          '',
          'Mira Rao',
        ].indexed)
          PhoneContact(
            localId: 'contact-$index',
            displayName: name,
            numbers: [
              PhoneContactNumber(
                value: '+91 98200 000${10 + index}',
                label: 'Mobile',
              ),
              if (index == 1) ...const [
                PhoneContactNumber(value: '098200 00011', label: 'Office'),
                PhoneContactNumber(value: '022 4000 0000', label: 'Home'),
                PhoneContactNumber(value: '98200 00090', label: 'Mobile'),
                PhoneContactNumber(value: '98200', label: 'Old'),
              ],
            ],
          ),
      ]);
}

class _WorkReads extends Fake implements ProgramWorkRepository {}

class _SetupReads extends Fake implements ProgramSetupRepository {}

/// Opens one review with [picked] contacts, never opens, or is refused.
class _PhoneImport extends PhoneImportRouteController {
  _PhoneImport.review({required this.picked}) : _opens = true, _error = null;
  _PhoneImport.waiting() : picked = false, _opens = false, _error = null;
  _PhoneImport.refused(Object this._error) : picked = false, _opens = false;

  final bool picked;
  final bool _opens;
  final Object? _error;

  @override
  String? readAccountId() => _uid;

  @override
  Future<ProgramWorkAccess> refreshAccess({
    required String programId,
    required String? accountId,
    String? organizerId,
    required bool Function() isCurrent,
  }) async => _access(ProgramStaffDuty.programCoordinator);

  @override
  Future<PhoneImportRouteSession> open({
    required String programId,
    required bool Function() isCurrent,
  }) async {
    if (_error case final error?) throw error;
    if (!_opens) return Completer<PhoneImportRouteSession>().future;
    final access = _access(ProgramStaffDuty.programCoordinator);
    final review = PhoneImportController(
      picker: const _PickedContacts(),
      homeDialCode: indiaDialCode,
    );
    final storage = MemoryCommandJournalStorage();
    final submission = PhoneImportSubmissionController(
      review: review,
      adapter: PhoneImportAdapter(
        workRepository: _WorkReads(),
        setupRepository: _SetupReads(),
        currentAccountId: readAccountId,
        currentProgramId: () => programId,
      ),
      retryStore: PhoneImportRetryStore(
        storage: () async => storage,
        currentAccountId: readAccountId,
      ),
      accountId: _uid,
      programId: programId,
      organizerId: access.organizerId,
      familySideLabels: const {
        PhoneImportFamilySide.partnerOne: 'Aditi’s family',
        PhoneImportFamilySide.partnerTwo: 'Kabir’s family',
        PhoneImportFamilySide.both: 'Both families',
      },
    );
    await submission.initialize();
    if (picked) await review.pickContacts();
    return PhoneImportRouteSession(
      accountId: _uid,
      access: access,
      review: review,
      submission: submission,
    );
  }
}

List<Object> _phoneImport(_PhoneImport Function() controller) => [
  ..._staff(),
  phoneImportRouteControllerProvider.overrideWith(controller),
];

/// Opens the contact with several numbers and ticks two of them.
Future<void> _chooseNumbers(WidgetTester tester) async {
  await _settleImport(tester);
  // In the middle, clear of the bar above and the button below.
  await Scrollable.ensureVisible(
    tester.element(find.text('Asha Shah')),
    alignment: 0.5,
  );
  await tester.pump();
  await tester.tap(find.text('Asha Shah'));
  await pumpFeatureUi(tester);
  await _tickNumbers(tester);
}

/// Leaves them as they were for the next theme.
Future<void> _closeNumbers(WidgetTester tester) async {
  await _tickNumbers(tester);
  Navigator.of(tester.element(find.byType(PhoneImportPersonSheet))).pop(false);
  await pumpFeatureUi(tester);
}

Future<void> _tickNumbers(WidgetTester tester) async {
  for (final number in const ['98200 00090', '+91 98200 00011']) {
    final tick = find.byKey(
      ValueKey<String>('phone-import-tick-$number'),
      skipOffstage: false,
    );
    // At large text the numbers are taller than the sheet, and the rows
    // below the fold are built as it scrolls.
    for (var tries = 0; tries < 30 && tick.evaluate().isEmpty; tries++) {
      await tester.drag(
        find.byType(PhoneImportPersonSheet),
        const Offset(0, -120),
      );
      await tester.pump();
    }
    await tester.ensureVisible(tick);
    await tester.pump();
    await tester.tap(tick);
    await tester.pump();
  }
}

Future<void> _settleImport(WidgetTester tester) async {
  await tester.runAsync(flushTestEventQueue);
  await pumpFeatureUi(tester);
}

// ---- A guest list from a file ---------------------------------------------

String _guestLine(int index) =>
    'Guest $index,+9198200${10000 + index},Household ${index ~/ 3},'
    'Family,SB ${200 + index},2026-12-11 12:20,Lakeview Haveli';

class _GuestListFile implements HostRosterFileService {
  const _GuestListFile({required this.readable});

  final bool readable;

  @override
  Future<PickedHostRosterFile?> pickRosterFile() async {
    if (!readable) {
      throw const HostRosterImportException(
        HostRosterImportIssue.unreadableXlsx,
      );
    }
    return PickedHostRosterFile(
      name: 'aditi-kabir-guest-list-final-with-hotels.csv',
      bytes: utf8.encode(
        [
          'Name,Phone,Household,Group,Flight,Arrival,Hotel',
          for (var index = 0; index < 240; index++) _guestLine(index),
        ].join('\n'),
      ),
    );
  }
}

List<Object> _fileImport({bool readable = true}) => [
  ..._staff(),
  ...plannerProgramReads,
  _coordinatorAccess,
  hostRosterFileServiceProvider.overrideWithValue(
    _GuestListFile(readable: readable),
  ),
  hostProgramImportCanDetachProvider(plannerProgramId).overrideWithValue(false),
];

/// Two guests a later list described differently.
final _differingGuests = [
  for (final (id, name, fields) in [
    (
      'guest-1',
      'Rohan Mehta',
      {
        ProgramGuestField.phoneE164: ['+919900001111', '+919900002222'],
        ProgramGuestField.email: ['rohan@example.com', null],
      },
    ),
    (
      'guest-2',
      'Asha Example',
      {
        ProgramGuestField.displayName: ['Asha Example', 'Asha E.'],
      },
    ),
  ])
    ProgramGuestDifference(
      guestId: id,
      displayName: name,
      revision: 1,
      fields: {
        for (final MapEntry(:key, :value) in fields.entries)
          key: [
            for (final (index, option) in value.indexed)
              ProgramGuestFieldOption(
                assertionId: '$id-${key.name}-$index',
                value: option,
                fromList: index > 0,
                observedAt: DateTime(2026, 10, 12 + index * 6),
                current: index == 0,
              ),
          ],
      },
    ),
];

Future<void> _pickFile(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('host-programme-import-file')));
  await pumpFeatureUi(tester);
}

// ---- Attendance and counts ------------------------------------------------

ProgramAttendanceReport _attendanceReport({required bool any}) =>
    ProgramAttendanceReport(
      programId: plannerProgramId,
      serverTime: DateTime(2026, 12, 14, 23),
      accessExpiresAt: null,
      programGuests: any ? 312 : 0,
      programInvitedGuests: any ? 312 : 0,
      programAttendingGuests: any ? 268 : 0,
      programCheckedInGuests: any ? 251 : 0,
      programNoShowGuests: any ? 17 : 0,
      functions: [
        if (any)
          for (final (index, function) in plannerFunctions.indexed)
            ProgramFunctionAttendance(
              functionId: function.functionId,
              invitedGuests: 312 - index * 20,
              respondedGuests: 284 - index * 20,
              attendingGuests: 240 - index * 18,
              attendingHeads: 268 - index * 18,
              maybeGuests: 12,
              declinedGuests: 32,
              noResponseGuests: 28,
              checkedInGuests: 221 - index * 18,
              checkedInHeads: 246 - index * 18,
              noShowGuests: 19,
              expectedGuests: 240 - index * 18,
              walkInGuests: 6,
              walkInHeads: 8,
              exceptions: const ProgramAttendanceExceptions(
                invitedNoResponseGuestIds: ['ritu'],
                declinedCheckedInGuestIds: [],
                noShowGuestIds: ['vikram'],
                walkInGuestIds: [],
              ),
            ),
      ],
    );

List<Object> _attendance({ProgramAttendanceReport? report, Object? error}) => [
  ...plannerCaptureOverrides(),
  hostProgramAttendanceControllerProvider(plannerProgramId).overrideWithValue(
    HostProgramReport(program: plannerState, value: report, error: error),
  ),
];

ProgramStakeholderCounts _stakeholderCounts({required bool any}) =>
    ProgramStakeholderCounts(
      programId: staffProgramId,
      serverTime: staffNightNow,
      accessExpiresAt: null,
      guestCount: any ? 312 : 0,
      householdCount: any ? 118 : 0,
      functions: [
        if (any)
          for (final (index, function) in staffFunctions.indexed)
            ProgramFunctionCounts(
              functionId: function.functionId,
              status: ProgramFunctionStatus.scheduled,
              invitedCount: 312 - index * 10,
              rsvpPending: 28,
              rsvpAttending: 240 - index * 12,
              rsvpDeclined: 32,
              rsvpMaybe: 12,
              expectedHeads: 268 - index * 12,
              checkedInHeads: index == 0 ? 246 : 0,
              noShowCount: index == 0 ? 19 : 0,
            ),
      ],
      hotels: [
        if (any) ...const [
          ProgramHotelOccupancy(
            hotelId: staffHotelId,
            routedGuestCount: 143,
            arrivedGuestCount: 121,
            legCount: 62,
          ),
          ProgramHotelOccupancy(
            hotelId: 'lakeshore',
            routedGuestCount: 88,
            arrivedGuestCount: 40,
            legCount: 31,
          ),
        ],
      ],
      foodNeeds: [
        if (any) ...const [
          (need: ProgramFoodNeed.jain, guests: 64),
          (need: ProgramFoodNeed.vegan, guests: 18),
          (need: ProgramFoodNeed.nutAllergy, guests: 7),
        ],
      ],
    );

List<Object> _counts(HostProgramShareState state) => [
  ..._staff(),
  ...plannerProgramReads,
  hostProgramShareControllerProvider(staffProgramId).overrideWithValue(state),
];

HostProgramShareState _countsState({required bool any}) =>
    HostProgramShareState(
      access: _access(ProgramStaffDuty.stakeholderViewer),
      counts: _stakeholderCounts(any: any),
    );

// ---- Moments --------------------------------------------------------------

const _momentScope = OrganizerMomentScope.program(plannerProgramId);

OrganizerMoment _moment(
  int index,
  String name,
  String status, {
  Map<String, Object?> initiation = const {'kind': 'manual'},
}) => OrganizerMoment.fromCallableData({
  'momentId': 'moment-$index',
  'scope': const {'kind': 'program', 'programId': plannerProgramId},
  'name': name,
  'initiation': initiation,
  'sense': 'audience',
  'audience': const {'kind': 'households'},
  'action': const {
    'kind': 'push',
    'notificationType': 'moment',
    'preferenceKey': 'moments',
  },
  'status': status,
  'origin': 'organizer',
  'revision': 1 + index,
  if (status == 'armed')
    'approval': {'approvedByUid': 'meher', 'approvedAtMillis': 1799000000000},
});

final _moments = [
  _moment(
    0,
    'Airport pickup nudge for everyone landing before noon on Friday',
    'armed',
    initiation: const {'kind': 'scheduled', 'atMillis': 1800000000000},
  ),
  _moment(1, 'Welcome note', 'draft'),
  _moment(
    2,
    'Ceremony heads-up',
    'paused',
    initiation: const {
      'kind': 'anchored',
      'anchorKind': 'scopeStart',
      'offsetMinutes': -60,
    },
  ),
  _moment(3, 'Shuttle to the Durbar hall', 'draft'),
  _moment(4, 'Thank you and travel home', 'draft'),
];

class _Moments extends OrganizerMomentsController {
  _Moments(this._read);

  final Stream<OrganizerMomentsState> Function() _read;

  @override
  Stream<OrganizerMomentsState> build(OrganizerMomentScope scope) => _read();
}

List<Object> _momentsFrom(Stream<OrganizerMomentsState> Function() read) => [
  ..._staff(),
  organizerMomentsControllerProvider(
    _momentScope,
  ).overrideWith(() => _Moments(read)),
];

// ---- One event's door, from the work list ---------------------------------

HostEventOperatorAccess _operator({String status = 'active'}) =>
    HostEventOperatorAccess(
      eventId: doorEvent.id,
      organizerId: hostTodayOrganizer.id,
      title: 'Tuesday Trivia Night',
      startAt: doorEvent.startTime,
      endAt: doorEvent.endTime,
      eventStatus: status,
      actorRole: HostEventOperatorRole.operator,
      permissions: const {
        HostEventOperatorPermission.viewRoster,
        HostEventOperatorPermission.setAttendance,
        HostEventOperatorPermission.reviewRuntimeClaims,
      },
      grantExpiresAt: DateTime(2026, 10, 28, 1),
    );

List<Object> _workEvent(AsyncValue<HostEventOperatorAccess> access) => [
  ...doorCaptureOverrides(),
  hostEventOperatorAccessProvider(doorEvent.id).overrideWithValue(access),
];

/// The person who looks after two groups on a run, as staff read them.
class _Groups extends Fake implements EventGroupDutyRepository {
  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) async => groupDuties(
    groups: [
      groupDutyWire(guests: const {'g1': 'Asha Menon', 'g2': 'Dev Patel'}),
      groupDutyWire(
        groupId: 'easy',
        label: 'Easy pace',
        duty: AssistanceGroupDuty.sweep,
        guests: const {'g3': 'Rhea Kapoor'},
      ),
    ],
  );
}

final _groupsNow = DateTime.fromMillisecondsSinceEpoch(departureNow);

List<Object> _workGroups() => [
  appClockProvider.overrideWithValue(AppClock.custom(() => _groupsNow)),
  uidProvider.overrideWith((ref) => Stream.value(groupDutyStaff)),
  hostEventOperatorAccessProvider('event-1').overrideWith(
    (ref) async => throw const PermissionException('No door access.'),
  ),
  hostOwnEventStaffGrantProvider(
    eventId: 'event-1',
    uid: groupDutyStaff,
  ).overrideWith(
    (ref) => Stream.value(
      HostOwnEventStaffGrant(
        eventId: 'event-1',
        organizerId: 'org-1',
        uid: groupDutyStaff,
        role: 'eventOperator',
        status: 'active',
        permissions: const {},
        expiresAt: _groupsNow.add(const Duration(hours: 1)),
        hasOperatorExpiry: true,
        operatorExpiresAt: null,
        groupDutiesExpireAt: _groupsNow.add(const Duration(hours: 1)),
      ),
    ),
  ),
  eventGroupDutyRepositoryProvider.overrideWithValue(_Groups()),
];

final hostWorkPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_work_hotel_rooms',
    routeIds: const <String>['hostWorkHotelRoomsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotelRooms(AsyncData(_rooms(any: true))),
    builder: (context) => const ProgramHotelRoomsScreen(
      programId: staffProgramId,
      hotelId: staffHotelId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_hotel_rooms_stay_sheet',
    routeIds: const <String>['hostWorkHotelRoomsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotelRooms(AsyncData(_rooms(any: true))),
    includeOverlays: true,
    drive: (tester) async {
      await tester.tap(find.text('Neha Mehra'));
      await pumpFeatureUi(tester);
    },
    builder: (context) => const ProgramHotelRoomsScreen(
      programId: staffProgramId,
      hotelId: staffHotelId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_hotel_rooms_empty',
    routeIds: const <String>['hostWorkHotelRoomsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotelRooms(AsyncData(_rooms(any: false))),
    builder: (context) => const ProgramHotelRoomsScreen(
      programId: staffProgramId,
      hotelId: staffHotelId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_hotel_rooms_loading',
    routeIds: const <String>['hostWorkHotelRoomsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotelRooms(const AsyncLoading<ProgramHotelRooms>()),
    builder: (context) => const ProgramHotelRoomsScreen(
      programId: staffProgramId,
      hotelId: staffHotelId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_hotel_rooms_error',
    routeIds: const <String>['hostWorkHotelRoomsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _hotelRooms(
      AsyncError<ProgramHotelRooms>(
        StateError('Rooms could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => const ProgramHotelRoomsScreen(
      programId: staffProgramId,
      hotelId: staffHotelId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_guests',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(AsyncData(plannerGuests)),
    builder: (context) =>
        StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
  ),
  ScreenCaptureEntry(
    id: 'host_work_guests_empty',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(
      const AsyncData(
        ProgramGuestListPage(
          programId: staffProgramId,
          guests: [],
          households: [],
          functionGuests: [],
          groups: [],
        ),
      ),
    ),
    builder: (context) =>
        StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
  ),
  ScreenCaptureEntry(
    id: 'host_work_guests_loading',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(const AsyncLoading<ProgramGuestListPage>()),
    builder: (context) =>
        StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
  ),
  ScreenCaptureEntry(
    id: 'host_work_guests_error',
    routeIds: const <String>['hostWorkGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _guests(
      AsyncError<ProgramGuestListPage>(
        StateError('Guests could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
  ),
  ScreenCaptureEntry(
    id: 'host_work_phone_import',
    routeIds: const <String>['hostWorkPhoneImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _phoneImport(() => _PhoneImport.review(picked: true)),
    drive: _settleImport,
    builder: (context) => const PhoneImportScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_phone_import_numbers',
    routeIds: const <String>['hostWorkPhoneImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _phoneImport(() => _PhoneImport.review(picked: true)),
    includeOverlays: true,
    drive: _chooseNumbers,
    cleanup: _closeNumbers,
    builder: (context) => const PhoneImportScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_phone_import_empty',
    routeIds: const <String>['hostWorkPhoneImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _phoneImport(() => _PhoneImport.review(picked: false)),
    drive: _settleImport,
    builder: (context) => const PhoneImportScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_phone_import_loading',
    routeIds: const <String>['hostWorkPhoneImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _phoneImport(_PhoneImport.waiting),
    builder: (context) => const PhoneImportScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_phone_import_error',
    routeIds: const <String>['hostWorkPhoneImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _phoneImport(
      () => _PhoneImport.refused(
        const PermissionException('No access to this wedding.'),
      ),
    ),
    drive: _settleImport,
    builder: (context) => const PhoneImportScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _fileImport(),
    drive: _pickFile,
    builder: (context) =>
        const HostProgramImportScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import_empty',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _fileImport(),
    builder: (context) =>
        const HostProgramImportScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import_typed',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _fileImport(),
    drive: (tester) async {
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('host-program-guest-names')),
          matching: find.byType(EditableText),
        ),
        'Asha Mehra\nKabir Rao, +919876500001\nTara Rao, 98765 00002',
      );
      await pumpFeatureUi(tester);
    },
    builder: (context) =>
        const HostProgramImportScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_guest_sheet',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _staff(),
    builder: (context) => HostProgramGuestSheet(
      guest: plannerGuests.guests.first,
      households: plannerGuests.households,
      groups: plannerGuests.groups,
      onSave: (_) async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_household_sheet',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _staff(),
    builder: (context) => HostProgramHouseholdSheet(
      guests: plannerGuests.guests,
      households: plannerGuests.households,
      household: plannerGuests.households.first,
      onSave: (_) async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import_differences',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._staff(),
      ...plannerProgramReads,
      _coordinatorAccess,
      hostRosterFileServiceProvider.overrideWithValue(
        const _GuestListFile(readable: true),
      ),
      hostProgramImportCanDetachProvider(
        plannerProgramId,
      ).overrideWithValue(true),
      programGuestDifferencesProvider(plannerProgramId).overrideWithValue(
        AsyncData(ProgramGuestDifferences(guests: _differingGuests)),
      ),
    ],
    builder: (context) =>
        const HostProgramImportScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import_difference_sheet',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _staff(),
    builder: (context) => HostProgramGuestDifferenceSheet(
      guest: _differingGuests.first,
      onSave: (_) {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_import_error',
    routeIds: const <String>['hostWorkImportScreen', 'hostProgramImportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _fileImport(readable: false),
    drive: _pickFile,
    builder: (context) =>
        const HostProgramImportScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_attendance_report',
    routeIds: const <String>['hostWorkAttendanceReportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attendance(report: _attendanceReport(any: true)),
    builder: (context) =>
        const HostProgramAttendanceScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_attendance_report_empty',
    routeIds: const <String>['hostWorkAttendanceReportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attendance(report: _attendanceReport(any: false)),
    builder: (context) =>
        const HostProgramAttendanceScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_attendance_report_loading',
    routeIds: const <String>['hostWorkAttendanceReportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attendance(),
    builder: (context) =>
        const HostProgramAttendanceScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_attendance_report_error',
    routeIds: const <String>['hostWorkAttendanceReportScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _attendance(
      error: StateError('Attendance could not load'),
    ),
    builder: (context) =>
        const HostProgramAttendanceScreen(programId: plannerProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_counts',
    routeIds: const <String>['hostWorkCountsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _counts(_countsState(any: true)),
    builder: (context) =>
        const HostProgramShareScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_counts_empty',
    routeIds: const <String>['hostWorkCountsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _counts(_countsState(any: false)),
    builder: (context) =>
        const HostProgramShareScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_counts_loading',
    routeIds: const <String>['hostWorkCountsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _counts(const HostProgramShareState()),
    builder: (context) =>
        const HostProgramShareScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_work_counts_error',
    routeIds: const <String>['hostWorkCountsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _counts(
      HostProgramShareState(error: StateError('Counts could not load')),
    ),
    builder: (context) =>
        const HostProgramShareScreen(programId: staffProgramId),
  ),
  ScreenCaptureEntry(
    id: 'host_program_moments',
    routeIds: const <String>['hostProgramMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _momentsFrom(
      () => Stream.value(OrganizerMomentsState(moments: _moments)),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'Aditi and Kabir’s wedding',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_moment_sheet',
    routeIds: const <String>['hostProgramMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _momentsFrom(
      () => Stream.value(OrganizerMomentsState(moments: _moments)),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'Aditi and Kabir’s wedding',
    ),
    drive: (tester) async {
      await tester.tap(find.text('Welcome note'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_program_moments_empty',
    routeIds: const <String>['hostProgramMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _momentsFrom(
      () => Stream.value(const OrganizerMomentsState(moments: [])),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'Aditi and Kabir’s wedding',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_moments_loading',
    routeIds: const <String>['hostProgramMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _momentsFrom(
      () => Completer<OrganizerMomentsState>().future.asStream(),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'Aditi and Kabir’s wedding',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_moments_error',
    routeIds: const <String>['hostProgramMomentsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _momentsFrom(
      () => Stream.error(StateError('Moments could not load')),
    ),
    builder: (context) => const OrganizerMomentsScreen(
      scope: _momentScope,
      scopeTitle: 'Aditi and Kabir’s wedding',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_work_event',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _workEvent(AsyncData(_operator())),
    builder: (context) => StaffEventScreen(eventId: doorEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'host_work_event_groups',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _workGroups(),
    builder: (context) => const StaffEventScreen(eventId: 'event-1'),
  ),
  ScreenCaptureEntry(
    id: 'host_work_event_cancelled',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _workEvent(AsyncData(_operator(status: 'cancelled'))),
    builder: (context) => StaffEventScreen(eventId: doorEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'host_work_event_loading',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _workEvent(
      const AsyncLoading<HostEventOperatorAccess>(),
    ),
    builder: (context) => StaffEventScreen(eventId: doorEvent.id),
  ),
  ScreenCaptureEntry(
    id: 'host_work_event_error',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _workEvent(
      AsyncError<HostEventOperatorAccess>(
        StateError('Event access could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) => StaffEventScreen(eventId: doorEvent.id),
  ),
];
