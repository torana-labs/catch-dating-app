import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_hotel_rooms_screen.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/program_operations_notice.dart';
import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_lodging_providers.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/staff_captures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';

typedef _Live<T> = ({
  T value,
  DateTime? snapshotAt,
  DateTime? snapshotExpiresAt,
});

_Live<T> _live<T>(T value) =>
    (value: value, snapshotAt: null, snapshotExpiresAt: null);

AsyncValue<T> _failed<T>([Object? error]) =>
    AsyncError<T>(error ?? StateError('No signal'), StackTrace.empty);

/// Read once, then failed to read again.
AsyncValue<T> _stale<T>(T value, [Object? error]) =>
    // ignore: invalid_use_of_internal_member, Riverpod builds this value itself on a failed refresh.
    _failed<T>(error).copyWithPrevious(AsyncData(value), isRefresh: false);

const _noWork = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.none,
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  List<Object> overrides, {
  bool still = true,
}) async {
  tester.view.physicalSize = const Size(390, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        uidProvider.overrideWithValue(const AsyncData<String?>('pooja')),
        isObviouslyOfflineProvider.overrideWithValue(false),
        ...overrides.cast(),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  // An outline never stops moving.
  await (still
      ? pumpFeatureUi(tester)
      : pumpFeatureUiFor(tester, const Duration(milliseconds: 200)));
}

List<Object> _operations([AsyncValue<ProgramOperationsState>? value]) => [
  programOperationsStateProvider(
    staffProgramId,
  ).overrideWithValue(value ?? const AsyncData(ProgramOperationsState())),
];

List<Object> _access([AsyncValue<_Live<ProgramWorkAccess>>? value]) => [
  programWorkEntryProvider(
    staffProgramId,
    null,
  ).overrideWithValue(value ?? AsyncData(_live(staffAccess()))),
];

void main() {
  group('work', () {
    List<Object> reads({
      required AsyncValue<HostWorkAssignments> work,
      AsyncValue<List<ProgramStaffInvite>> invites = const AsyncData([]),
    }) => [
      hostWorkAssignmentsProvider.overrideWithValue(work),
      myProgramStaffInvitesProvider.overrideWithValue(invites),
    ];
    final nothing = find.text('No work here yet');

    testWidgets('says there is none only once work and invites both answered', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffWorkCapture(),
        reads(work: const AsyncData(_noWork)),
      );
      expect(nothing, findsOneWidget);
    });

    testWidgets('invites still loading are not no work', (tester) async {
      await _pump(
        tester,
        hostStaffWorkCapture(),
        reads(work: const AsyncData(_noWork), invites: const AsyncLoading()),
        still: false,
      );
      expect(nothing, findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });

    testWidgets('invites that failed are not no work, and can be tried again', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffWorkCapture(),
        reads(work: const AsyncData(_noWork), invites: _failed()),
      );
      expect(nothing, findsNothing);
      expect(find.text('We couldn’t load your work'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('work that failed beside an invite says so under it', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffWorkCapture(),
        reads(work: _failed(), invites: AsyncData([staffInvite()])),
      );
      expect(find.text('Join'), findsOneWidget);
      expect(find.text('We couldn’t load your work'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('Try again reads the invites that failed, not the work', (
      tester,
    ) async {
      var workReads = 0;
      var inviteReads = 0;
      await _pump(tester, hostStaffWorkCapture(), [
        hostWorkAssignmentsProvider.overrideWith((ref) {
          workReads++;
          return Stream.value(_noWork);
        }),
        myProgramStaffInvitesProvider.overrideWith((ref) {
          inviteReads++;
          return inviteReads == 1
              ? Stream.error(StateError('No signal'))
              : Stream.value([staffInvite()]);
        }),
      ]);
      await tester.tap(find.text('Try again'));
      await pumpFeatureUi(tester);
      expect(find.text('Join'), findsOneWidget);
      expect((workReads, inviteReads), (1, 2));
    });
  });

  group('what was read stays when reading it again fails', () {
    List<Object> arrivals(AsyncValue<_Live<ProgramArrivalsRoster>> value) => [
      ..._operations(),
      ..._access(),
      programArrivalsRosterViewProvider(
        staffProgramId,
        staffStationId,
      ).overrideWithValue(value),
    ];

    testWidgets('arrivals keep their parties', (tester) async {
      await _pump(
        tester,
        hostStaffArrivalsCapture(),
        arrivals(_stale(_live(staffRoster()))),
      );
      expect(find.text('The Sharma family, 5 people'), findsOneWidget);
      expect(find.text('We couldn’t load arrivals'), findsNothing);
    });

    testWidgets('but not once this person’s access has ended', (tester) async {
      await _pump(
        tester,
        hostStaffArrivalsCapture(),
        arrivals(
          _stale(
            _live(staffRoster()),
            const PermissionException('Access ended.'),
          ),
        ),
      );
      expect(find.text('The Sharma family, 5 people'), findsNothing);
      expect(find.text('We couldn’t load arrivals'), findsOneWidget);
    });

    testWidgets('work saved on the phone can still be sent when the arrivals '
        'fail', (tester) async {
      await _pump(tester, hostStaffArrivalsCapture(), [
        ..._operations(
          AsyncData(ProgramOperationsState(outbox: staffOfflineOutbox())),
        ),
        ..._access(),
        programArrivalsRosterViewProvider(
          staffProgramId,
          staffStationId,
        ).overrideWithValue(_failed()),
      ]);
      expect(find.text('We couldn’t load arrivals'), findsOneWidget);
      expect(find.text('Send now'), findsOneWidget);
    });

    testWidgets('hotel stays keep the board', (tester) async {
      await _pump(
        tester,
        const ProgramHotelRoomsScreen(
          programId: staffProgramId,
          hotelId: staffHotelId,
        ),
        [
          ..._operations(),
          programHotelRoomsProvider(
            staffProgramId,
            staffHotelId,
          ).overrideWithValue(_stale(staffRooms())),
        ],
      );
      expect(find.text('Lakeview Haveli'), findsWidgets);
      expect(find.text('We couldn’t load hotel stays'), findsNothing);
    });
  });

  testWidgets('hotel stays that failed read again on Try again', (
    tester,
  ) async {
    var reads = 0;
    await _pump(
      tester,
      const ProgramHotelRoomsScreen(
        programId: staffProgramId,
        hotelId: staffHotelId,
      ),
      [
        ..._operations(),
        programHotelRoomsProvider(staffProgramId, staffHotelId).overrideWith((
          ref,
        ) async* {
          reads++;
          if (reads == 1) throw StateError('No signal');
          yield staffRooms();
        }),
      ],
    );
    expect(find.text('We couldn’t load hotel stays'), findsOneWidget);
    expect(find.text('Everyone here has a stay'), findsNothing);
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Lakeview Haveli'), findsWidgets);
    expect(reads, 2);
  });

  testWidgets('only Open says nothing needs this person', (tester) async {
    await _pump(tester, hostStaffAlertsCapture(), [
      ..._access(),
      programLiveBoardViewProvider(staffProgramId).overrideWithValue(
        AsyncData(
          _live(
            ProgramLiveBoard(
              programId: staffProgramId,
              generatedAt: staffNightNow,
              now: null,
              tonight: const [],
              expected: 0,
              atCurb: 0,
              disrupted: 0,
              alerts: const [],
              truncated: false,
            ),
          ),
        ),
      ),
    ]);
    expect(find.text('Nothing needs you right now'), findsOneWidget);
    await tester.tap(find.text('Mine 0'));
    await pumpFeatureUi(tester);
    expect(find.text('Nothing needs you right now'), findsNothing);
    expect(find.text('No alerts are yours right now'), findsOneWidget);
    await tester.tap(find.text('Done 0'));
    await pumpFeatureUi(tester);
    expect(find.text('No alerts are done yet'), findsOneWidget);
  });

  group('dispatch', () {
    List<Object> reads({
      AsyncValue<_Live<ProgramArrivalsRoster>>? arrivals,
      AsyncValue<_Live<ProgramWorkAccess>>? access,
      AsyncValue<List<ProgramVendorOption>> vendors = const AsyncData(
        staffVendors,
      ),
    }) => [
      ..._operations(),
      ..._access(access),
      programTransportPlanViewProvider(
        staffProgramId,
        staffStationId,
      ).overrideWithValue(AsyncData(_live(staffPlan()))),
      programArrivalsRosterViewProvider(
        staffProgramId,
        staffStationId,
      ).overrideWithValue(arrivals ?? AsyncData(_live(staffRoster()))),
      programVendorsStreamProvider(staffProgramId).overrideWithValue(vendors),
    ];
    bool aCarCanGo(WidgetTester tester) => tester
        .widgetList<StaffDispatchCarCard>(find.byType(StaffDispatchCarCard))
        .any((car) => car.onDispatch != null);

    testWidgets('a car can go once the arrivals and the access are known', (
      tester,
    ) async {
      await _pump(tester, hostStaffDispatchCapture(), reads());
      expect(aCarCanGo(tester), isTrue);
    });

    testWidgets('arrivals that failed keep the cars and say why none can go', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffDispatchCapture(),
        reads(arrivals: _failed()),
      );
      expect(find.text('6/6'), findsOneWidget);
      expect(find.text('We couldn’t load arrivals'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(aCarCanGo(tester), isFalse);
    });

    testWidgets('access that failed says so instead of a tap doing nothing', (
      tester,
    ) async {
      await _pump(tester, hostStaffDispatchCapture(), reads(access: _failed()));
      expect(find.text('We couldn’t load your access'), findsOneWidget);
      expect(aCarCanGo(tester), isFalse);
    });

    testWidgets('vendors that failed can be tried again in the sheet', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffDispatchCapture(sheet: true),
        reads(vendors: _failed()),
      );
      expect(
        find.text('The vendors did not load. You can dispatch without one.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  testWidgets('someone without the guest desk is told so, even when the guest '
      'list refuses them', (tester) async {
    await _pump(
      tester,
      StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
      [
        ..._access(),
        programGuestListProvider(staffProgramId).overrideWithValue(
          _failed(const PermissionException('Not your list.')),
        ),
      ],
    );
    expect(find.text('The guest desk isn’t your job yet'), findsOneWidget);
    expect(find.text('We couldn’t load the guest list'), findsNothing);
  });

  testWidgets('a guest whose household did not come with the list is still '
      'on it', (tester) async {
    final access = staffAccess();
    await _pump(
      tester,
      StaffGuestsScreen(programId: staffProgramId, now: () => staffDayNow),
      [
        ..._access(
          AsyncData(
            _live(
              ProgramWorkAccess(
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
              ),
            ),
          ),
        ),
        programGuestListProvider(staffProgramId).overrideWithValue(
          const AsyncData(
            ProgramGuestListPage(
              programId: staffProgramId,
              guests: [
                ProgramGuestRow(
                  guestId: 'g1',
                  displayName: 'Meera Iyer',
                  householdId: 'not-in-the-list',
                  groupIds: [],
                  invitationStatus: 'invited',
                  rsvpStatus: 'pending',
                  revision: 1,
                ),
              ],
              households: [],
              functionGuests: [],
              groups: [],
            ),
          ),
        ),
        programGuestGroupListProvider(
          staffProgramId,
        ).overrideWithValue(_failed()),
        programHouseholdListProvider(
          staffProgramId,
        ).overrideWithValue(const AsyncData([])),
      ],
    );
    expect(find.text('Meera Iyer'), findsOneWidget);
    expect(find.text('No guests yet'), findsNothing);
    // The groups are a read of their own, and say so when it fails.
    expect(find.text('We couldn’t load groups'), findsOneWidget);
  });

  group('who waits at the desk', () {
    List<Object> reads(AsyncValue<ProgramHotelRooms> rooms) => [
      ..._access(),
      programHotelInboundStreamProvider(
        staffProgramId,
        staffHotelId,
      ).overrideWithValue(AsyncData(staffInbound())),
      programHotelRoomsProvider(
        staffProgramId,
        staffHotelId,
      ).overrideWithValue(rooms),
    ];

    testWidgets('a room board that failed says so and can be tried again', (
      tester,
    ) async {
      await _pump(tester, hostStaffHotelDeskCapture(), reads(_failed()));
      expect(find.text('At the desk now'), findsOneWidget);
      expect(find.text('We couldn’t load the desk'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Nobody is waiting'), findsNothing);
      // The cars come from another read, and stay.
      expect(find.text('2 cars on the way'), findsOneWidget);
    });

    testWidgets('a room board still loading is not an empty desk', (
      tester,
    ) async {
      await _pump(
        tester,
        hostStaffHotelDeskCapture(),
        reads(const AsyncLoading()),
        still: false,
      );
      expect(find.text('At the desk now'), findsOneWidget);
      expect(find.text('Nobody is waiting'), findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });

  testWidgets('a room search that finds nobody clears back to every room', (
    tester,
  ) async {
    await _pump(tester, hostStaffHotelRoomsCapture(), [
      programLodgingHotelBoardProvider(
        staffProgramId,
        staffHotelId,
      ).overrideWithValue(AsyncData(staffHotelBoard())),
    ]);
    await tester.enterText(find.byType(EditableText), 'Zoya');
    await pumpFeatureUi(tester);
    expect(find.text('Nobody matches that name'), findsOneWidget);
    expect(find.text('Anil Mehra, Sunita Mehra'), findsNothing);
    await tester.tap(find.text('Clear search'));
    await pumpFeatureUi(tester);
    expect(find.text('Nobody matches that name'), findsNothing);
    expect(find.textContaining('Anil Mehra'), findsOneWidget);
  });

  testWidgets('a door search that finds nobody clears back to the guests, and '
      'keeps the keyboard', (tester) async {
    await _pump(tester, hostStaffDoorCapture(), [
      ..._operations(),
      ..._access(),
      programFunctionDoorViewWithSnapshotProvider(
        staffProgramId,
        staffSangeetId,
      ).overrideWithValue(AsyncData(_live(staffDoorView()))),
    ]);
    await tester.enterText(find.byType(EditableText), 'Zoya');
    await pumpFeatureUi(tester);
    expect(find.text('Nobody matches that name'), findsOneWidget);
    expect(find.text('Nobody expected right now'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    await tester.tap(find.text('Clear search'));
    await pumpFeatureUi(tester);
    expect(find.text('Nobody matches that name'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('staff-door-guest-mehra')),
      findsOneWidget,
    );
  });

  group('saved changes', () {
    const sheet = ProgramOperationReviewSheet(
      programId: staffProgramId,
      accountId: 'pooja',
      pickupPointId: null,
    );
    final roster = programArrivalsRosterViewProvider(staffProgramId, null);
    List<Object> reads(
      AsyncValue<ProgramOperationsState> operations, {
      AsyncValue<_Live<ProgramArrivalsRoster>>? arrivals,
    }) => [
      ..._operations(operations),
      roster.overrideWithValue(arrivals ?? AsyncData(_live(staffRoster()))),
    ];
    final nothing = find.text('No changes to review');
    ProgramOperationsState needsReview(ProgramOperationOutboxEntry entry) =>
        ProgramOperationsState(
          outbox: ProgramOperationOutboxSummary([
            ProgramOperationOutboxEntry.fromJson({
              ...entry.toJson(),
              'status': ProgramOperationOutboxStatus.needsReview.name,
            }),
          ]),
        );

    testWidgets('says there are none only once the phone was read', (
      tester,
    ) async {
      await _pump(
        tester,
        const Material(child: sheet),
        reads(const AsyncData(ProgramOperationsState())),
      );
      expect(nothing, findsOneWidget);
    });

    testWidgets('still loading is not none', (tester) async {
      await _pump(
        tester,
        const Material(child: sheet),
        reads(const AsyncLoading()),
        still: false,
      );
      expect(nothing, findsNothing);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });

    testWidgets('failed is not none, and can be tried again', (tester) async {
      await _pump(tester, const Material(child: sheet), reads(_failed()));
      expect(nothing, findsNothing);
      expect(find.text('We couldn’t load saved changes'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('a door change and a walk-in are named as what they are', (
      tester,
    ) async {
      await _pump(
        tester,
        const Material(child: sheet),
        reads(
          AsyncData(
            needsReview(
              ProgramOperationOutboxEntry.walkIn(
                programId: staffProgramId,
                functionId: staffSangeetId,
                displayName: 'Tara Sen',
                clientOperationId: 'walkin_1',
                createdAt: staffNightNow,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Tara Sen'), findsOneWidget);
      expect(find.text('Guest journey disrupted'), findsNothing);

      await _pump(
        tester,
        const Material(child: sheet),
        reads(
          AsyncData(
            needsReview(
              ProgramOperationOutboxEntry.doorAction(
                programId: staffProgramId,
                functionId: staffSangeetId,
                guestId: 'mehra',
                action: 'checkIn',
                clientOperationId: 'door_1',
                createdAt: staffNightNow,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Check in'), findsOneWidget);
      expect(find.text('Guest journey disrupted'), findsNothing);
    });

    testWidgets('a guest’s name still loading is not unavailable', (
      tester,
    ) async {
      final claim = needsReview(
        ProgramOperationOutboxEntry.legObservation(
          programId: staffProgramId,
          legId: 'mehra',
          action: 'claim',
          clientOperationId: 'claim_1',
          createdAt: staffDayNow,
          expectedRevision: 1,
        ),
      );
      final unavailable = find.text(
        'Guest details unavailable at this station',
      );
      await _pump(
        tester,
        const Material(child: sheet),
        reads(AsyncData(claim), arrivals: const AsyncLoading()),
        still: false,
      );
      expect(unavailable, findsNothing);
      await _pump(
        tester,
        const Material(child: sheet),
        reads(AsyncData(claim), arrivals: _failed()),
      );
      expect(unavailable, findsOneWidget);
    });
  });
}
