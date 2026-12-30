import 'dart:async';

import 'package:catch_audience/data/host_roster_file_service.dart';
import 'package:catch_host_app/programs/planner/inbox/program_inbox_screen.dart';
import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/program_attendance_body.dart';
import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_function_body.dart';
import 'package:catch_host_app/programs/planner/program_household_body.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_body.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_screen.dart';
import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_live_board_body.dart';
import 'package:catch_host_app/programs/planner/program_photos_screen.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_rooms_body.dart';
import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_host_app/programs/planner/program_setup_body.dart';
import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/program_share_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/program_trips_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_photo_models.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/planner_storage_fixtures.dart';
import '../../support/programs/planner_whatsapp_fixtures.dart';
import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';
import 'planner_test_pump.dart';

final _failure = StateError('The read was refused');

Finder _key(String value) => find.byKey(ValueKey<String>(value));

/// The program without its guest list: still on its way, or refused.
HostProgramState _withoutGuests({Object? error}) => HostProgramState(
  status: HostProgramStatus.ready,
  detail: plannerDetail,
  error: error,
);

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen,
  List<Override> overrides, {
  Size size = plannerPhone,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
        hostProgramControllerProvider(
          plannerProgramId,
        ).overrideWithValue(plannerState),
        ...overrides,
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(loadCatchTestFonts);

  group('schedule', () {
    Widget body(HostProgramState state, {VoidCallback? onRetry}) =>
        HostProgramBody(
          state: state,
          onOpenFunction: (_) {},
          onAddFunction: () {},
          onWaiting: () {},
          onRetry: onRetry ?? () {},
        );

    testWidgets('a guest list that failed says so and reads again', (
      tester,
    ) async {
      var retried = 0;
      await pumpPlannerBody(
        tester,
        body(_withoutGuests(error: _failure), onRetry: () => retried++),
      );
      expect(find.text('Sangeet'), findsWidgets);
      final failed = _key('host-programme-guests-failed');
      expect(failed, findsOneWidget);
      await tester.tap(
        find.descendant(of: failed, matching: find.text('Try again')),
      );
      expect(retried, 1);
    });

    testWidgets('a guest list on its way is not a failure', (tester) async {
      await pumpPlannerBody(tester, body(_withoutGuests()));
      expect(_key('host-programme-guests-failed'), findsNothing);
    });
  });

  group('groups', () {
    testWidgets('loading and failed never say there are none', (tester) async {
      await pumpPlannerBody(
        tester,
        const ProgramGuestGroupsSection(groups: null, hotels: plannerHotels),
      );
      expect(find.text('Groups'), findsOneWidget);
      expect(find.text('No groups yet'), findsNothing);
      expect(find.text('Try again'), findsNothing);

      var retried = 0;
      await pumpPlannerBody(
        tester,
        ProgramGuestGroupsSection(
          groups: null,
          hotels: plannerHotels,
          error: _failure,
          onRetry: () => retried++,
        ),
      );
      expect(find.text('Groups'), findsOneWidget);
      expect(find.text('No groups yet'), findsNothing);
      await tester.tap(find.text('Try again'));
      expect(retried, 1);
    });

    testWidgets('none yet makes the first one', (tester) async {
      var made = 0;
      await pumpPlannerBody(
        tester,
        ProgramGuestGroupsSection(
          groups: const [],
          hotels: plannerHotels,
          onEditGroup: (_) => made++,
        ),
      );
      expect(find.text('No groups yet'), findsOneWidget);
      await tester.tap(_key('host-programme-group-new'));
      expect(made, 1);
    });
  });

  testWidgets('a failed invite list says so beside the team', (tester) async {
    var retried = 0;
    await pumpPlannerBody(
      tester,
      HostProgramTeamBody(
        state: HostProgramReport(
          program: plannerState,
          value: (staff: plannerStaff, invites: null),
        ),
        onRemove: null,
        onInvite: null,
        onInviteSomeone: () {},
        onRetry: () => retried++,
      ),
    );
    final failed = _key('host-programme-team-invites-failed');
    expect(failed, findsOneWidget);
    expect(find.text('Just you so far'), findsNothing);
    await tester.tap(
      find.descendant(of: failed, matching: find.text('Try again')),
    );
    expect(retried, 1);
  });

  group('adding a journey', () {
    Widget sheet({
      List<ProgramGuestRow>? guests,
      Object? error,
      VoidCallback? onRetry,
      VoidCallback? onAddGuests,
    }) => HostProgramJourneySheet(
      firstDay: plannerProgram.startsAt,
      pickupPoints: plannerPickups,
      hotels: plannerHotels,
      guests: guests,
      guestsError: error,
      onRetryGuests: onRetry,
      onAddGuests: onAddGuests,
    );

    testWidgets('an unread guest list is not an empty one', (tester) async {
      await pumpPlannerBody(tester, sheet());
      expect(find.text('Everyone has one'), findsNothing);
      expect(_key('host-program-journey-add-guests'), findsNothing);
      expect(_key('host-program-journey-failed'), findsNothing);
    });

    testWidgets('a failed guest list reads again', (tester) async {
      var retried = 0;
      await pumpPlannerBody(
        tester,
        sheet(error: _failure, onRetry: () => retried++),
      );
      final failed = _key('host-program-journey-failed');
      expect(failed, findsOneWidget);
      await tester.tap(
        find.descendant(of: failed, matching: find.text('Try again')),
      );
      expect(retried, 1);
    });

    testWidgets('with nobody on the list it leads to adding guests', (
      tester,
    ) async {
      var added = 0;
      await pumpPlannerBody(
        tester,
        sheet(guests: const [], onAddGuests: () => added++),
      );
      await tester.tap(_key('host-program-journey-add-guests'));
      expect(added, 1);
    });
  });

  group('one function', () {
    Widget body(
      HostProgramState state, {
      String functionId = 'sangeet',
      ValueChanged<HostProgramInvitation>? onInvitation,
      VoidCallback? onBack,
    }) => HostProgramFunctionBody(
      state: state,
      functionId: functionId,
      onInvitation: onInvitation ?? (_) {},
      onOpenDoor: () {},
      onCancel: () {},
      onRetry: () {},
      onBack: onBack ?? () {},
    );

    testWidgets('hand-picking waits for the guest list', (tester) async {
      final chosen = <HostProgramInvitation>[];
      // A function open to everyone, so Hand-picked is the change.
      final open = plannerFunctions.firstWhere((f) => !f.isSelectedGuests);
      await pumpPlannerBody(
        tester,
        body(
          _withoutGuests(error: _failure),
          functionId: open.functionId,
          onInvitation: chosen.add,
        ),
      );
      expect(
        tester
            .widget<CatchChoiceTile>(
              _key('host-programme-invitation-handPicked'),
            )
            .onTap,
        isNull,
      );

      await pumpPlannerBody(
        tester,
        body(
          plannerState,
          functionId: open.functionId,
          onInvitation: chosen.add,
        ),
      );
      await tester.tap(_key('host-programme-invitation-handPicked'));
      expect(chosen, [HostProgramInvitation.handPicked]);
    });

    testWidgets('one that is gone leads back', (tester) async {
      var back = 0;
      await pumpPlannerBody(
        tester,
        body(plannerState, functionId: 'gone', onBack: () => back++),
      );
      await tester.tap(_key('host-programme-function-back'));
      expect(back, 1);
    });
  });

  testWidgets('a household that is gone leads back', (tester) async {
    var back = 0;
    await pumpPlannerBody(
      tester,
      HostProgramHouseholdBody(
        state: plannerState,
        householdId: 'gone',
        onCall: (_) {},
        onSendLink: () {},
        onRetry: () {},
        onBack: () => back++,
      ),
    );
    await tester.tap(_key('host-programme-household-back'));
    expect(back, 1);
  });

  testWidgets('trips: a filter with no match keeps the filters and clears', (
    tester,
  ) async {
    for (final size in [plannerPhone, plannerDesktop]) {
      HostProgramTripFilter? filter;
      await pumpPlannerBody(
        tester,
        HostProgramTripsBody(
          state: plannerTripsReport,
          now: plannerNow,
          filter: const HostProgramTripFilter.vendor('Nobody'),
          onFilter: (value) => filter = value,
          onExport: () {},
          onOpenTrip: (_) {},
          onRetry: () {},
        ),
        size: size,
      );
      expect(find.text('No trips match this filter'), findsOneWidget);
      expect(find.byType(CatchTable), findsNothing);
      await tester.tap(_key('host-programme-trips-show-all'));
      expect(filter, const HostProgramTripFilter.all());
    }
  });

  testWidgets('counts: nobody invited is not everybody replied', (
    tester,
  ) async {
    Widget body(int invited) => HostProgramShareBody(
      state: HostProgramShareState(
        access: staffAccess(),
        counts: ProgramStakeholderCounts(
          programId: plannerProgramId,
          serverTime: plannerNow,
          accessExpiresAt: null,
          guestCount: invited,
          householdCount: 0,
          functions: [
            ProgramFunctionCounts(
              functionId: 'sangeet',
              status: ProgramFunctionStatus.scheduled,
              invitedCount: invited,
              rsvpPending: 0,
              rsvpAttending: invited,
              rsvpDeclined: 0,
              rsvpMaybe: 0,
              expectedHeads: invited,
              checkedInHeads: 0,
              noShowCount: 0,
            ),
          ],
          hotels: const [],
        ),
      ),
      onRetry: () {},
    );
    await pumpPlannerBody(tester, body(0));
    expect(find.text('Everyone has replied'), findsNothing);
    await pumpPlannerBody(tester, body(4));
    expect(find.text('Everyone has replied'), findsOneWidget);
  });

  testWidgets('attendance with no functions adds the first one', (
    tester,
  ) async {
    var added = 0;
    await pumpPlannerBody(
      tester,
      HostProgramAttendanceBody(
        state: HostProgramReport(
          program: plannerState,
          value: ProgramAttendanceReport(
            programId: plannerProgramId,
            serverTime: plannerNow,
            accessExpiresAt: null,
            programGuests: 0,
            programInvitedGuests: 0,
            programAttendingGuests: 0,
            programCheckedInGuests: 0,
            programNoShowGuests: 0,
            functions: const [],
          ),
        ),
        onExport: () {},
        onArchive: () {},
        onAddFunction: () => added++,
        onRetry: () {},
      ),
    );
    expect(find.text('No functions yet'), findsOneWidget);
    await tester.tap(_key('host-programme-attendance-add-function'));
    expect(added, 1);
  });

  group('rooms', () {
    Widget body(
      HostProgramRoomsState state, {
      VoidCallback? onBack,
      VoidCallback? onRetry,
      ValueChanged<String>? onHotel,
      ValueChanged<ProgramUnplacedGuest>? onSelectGuest,
      String? selectedGuestId,
    }) => HostProgramRoomsBody(
      state: state,
      selectedGuestId: selectedGuestId,
      onBack: onBack ?? () {},
      onHotel: onHotel ?? (_) {},
      onSelectGuest: onSelectGuest ?? (_) {},
      onPlace: (_) {},
      onSuggestAll: () {},
      onHotelDetails: () {},
      onOpenGuest: (_) {},
      onAddHotel: () {},
      onRetry: onRetry ?? () {},
    );

    testWidgets('keep the title, back and hotels while loading or failed', (
      tester,
    ) async {
      for (final error in <Object?>[null, _failure]) {
        var back = 0, retried = 0;
        String? hotel;
        await pumpPlannerBody(
          tester,
          body(
            HostProgramRoomsState(
              program: plannerState,
              hotelId: 'haveli',
              error: error,
            ),
            onBack: () => back++,
            onRetry: () => retried++,
            onHotel: (value) => hotel = value,
          ),
        );
        expect(find.text('Rooms'), findsOneWidget);
        expect(find.text('Everyone has a room'), findsNothing);
        expect(find.text('Nobody is staying here yet'), findsNothing);
        await tester.tap(findByTooltip('Back to the program'));
        expect(back, 1);
        await tester.tap(find.text(plannerHotels.last.name));
        expect(hotel, plannerHotels.last.hotelId);
        if (error != null) {
          expect(find.text('We couldn’t load rooms'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          expect(retried, 1);
        }
      }
    });

    testWidgets('a program still loading keeps the title and back', (
      tester,
    ) async {
      await pumpPlannerBody(
        tester,
        body(
          const HostProgramRoomsState(
            program: HostProgramState.loading(),
            hotelId: null,
          ),
        ),
      );
      expect(find.text('Rooms'), findsOneWidget);
      expect(findByTooltip('Back to the program'), findsOneWidget);
      expect(find.text('Add a hotel first'), findsNothing);
    });

    testWidgets('on a phone the rooms lead back to the list', (tester) async {
      ProgramUnplacedGuest? tapped;
      await pumpPlannerBody(
        tester,
        body(
          plannerRooms,
          selectedGuestId: 'priya',
          onSelectGuest: (guest) => tapped = guest,
        ),
      );
      await tester.tap(findByTooltip('Rooms'));
      expect(tapped?.guestId, 'priya');
    });
  });

  group('IDs', () {
    testWidgets('keep the title and back while loading or failed', (
      tester,
    ) async {
      for (final error in <Object?>[null, _failure]) {
        var back = 0, retried = 0;
        await pumpPlannerBody(
          tester,
          HostProgramIdTrackerBody(
            status: error == null
                ? HostProgramStatus.loading
                : HostProgramStatus.error,
            error: error,
            tracker: null,
            filter: HostProgramIdFilter.all,
            selectedGuestId: null,
            onBack: () => back++,
            onHotel: (_) {},
            onFilter: (_) {},
            onSelect: (_) {},
            onDecide: (_, _) {},
            onSendToHotels: null,
            onRemind: () {},
            onRetry: () => retried++,
          ),
        );
        expect(find.text('Nobody is staying at a hotel yet'), findsNothing);
        await tester.tap(findByTooltip('Back to the program'));
        expect(back, 1);
        if (error != null) {
          expect(find.text('We couldn’t load IDs'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          expect(retried, 1);
        }
      }
    });

    testWidgets('another hotel keeps the page while its list loads', (
      tester,
    ) async {
      final hotel = plannerIdTracker.hotels.first;
      final list = Completer<ProgramIdTracker>();
      await _pumpScreen(
        tester,
        const HostProgramIdTrackerScreen(programId: plannerProgramId),
        [
          programIdTrackerProvider(
            plannerProgramId,
            null,
          ).overrideWith((ref) async => plannerIdTracker),
          programIdTrackerProvider(
            plannerProgramId,
            hotel.hotelId,
          ).overrideWith((ref) => list.future),
        ],
      );
      await tester.tap(find.text('${hotel.name} ${hotel.staying}'));
      await tester.pump();
      expect(find.textContaining(hotel.name), findsWidgets);
      expect(findByTooltip('Back to the program'), findsOneWidget);
      expect(find.text('Nobody is staying at a hotel yet'), findsNothing);
      list.complete(plannerIdTracker);
      await pumpFeatureUi(tester);
      expect(find.text(plannerIdTracker.rows.first.displayName), findsWidgets);
    });
  });

  testWidgets('on a phone one ID leads back to the list', (tester) async {
    final row = plannerIdTracker.rows.first;
    ProgramIdTrackerRow? tapped;
    await pumpPlannerBody(
      tester,
      HostProgramIdTrackerBody(
        status: HostProgramStatus.ready,
        tracker: plannerIdTracker,
        filter: HostProgramIdFilter.all,
        selectedGuestId: row.guestId,
        onBack: () {},
        onHotel: (_) {},
        onFilter: (_) {},
        onSelect: (value) => tapped = value,
        onDecide: (_, _) {},
        onSendToHotels: null,
        onRemind: () {},
        onRetry: () {},
      ),
    );
    await tester.tap(findByTooltip('IDs for the hotels'));
    expect(tapped?.guestId, row.guestId);
  });

  testWidgets('today: a quiet day, and a day with travel and no function', (
    tester,
  ) async {
    var alerts = 0;
    Widget body(int expected) => HostProgramLiveBoardBody(
      status: HostProgramStatus.ready,
      board: ProgramLiveBoard(
        programId: plannerProgramId,
        generatedAt: plannerNow,
        now: null,
        tonight: const [],
        expected: expected,
        atCurb: 0,
        disrupted: 0,
        alerts: const [],
        truncated: false,
      ),
      onRetry: () {},
      onAction: (_, _) {},
      onAllAlerts: () => alerts++,
    );
    await pumpPlannerBody(tester, body(0));
    expect(find.text('Nothing on today'), findsOneWidget);
    await tester.tap(find.text('All alerts'));
    expect(alerts, 1);

    await pumpPlannerBody(tester, body(12));
    expect(find.text('Nothing on today'), findsNothing);
    expect(find.text('No functions tonight'), findsOneWidget);
    expect(find.text('Nothing needs you right now'), findsOneWidget);
  });

  testWidgets('vendors: loading, failed and none each say their own', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var retried = 0;
    Widget body({List<ProgramVendorOption>? vendors, Object? error}) =>
        HostProgramSetupBody(
          kind: HostProgramSetupKind.vendor,
          draft: const HostProgramSetupDraft(),
          revision: 0,
          onChanged: (_) {},
          vendors: vendors,
          vendorsError: error,
          onRetryVendors: () => retried++,
          nameFocus: focus,
        );
    await pumpPlannerBody(tester, body());
    expect(find.text('No vendors yet'), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(CatchSection), findsNWidgets(2));

    await pumpPlannerBody(tester, body(error: _failure));
    expect(find.text('No vendors yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await pumpPlannerBody(tester, body(vendors: const []));
    await tester.tap(_key('host-programme-setup-vendor-add'));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('photos: another album keeps the page, and a failure retries', (
    tester,
  ) async {
    var reads = 0;
    await _pumpScreen(
      tester,
      const HostProgramPhotosScreen(programId: plannerProgramId),
      [
        programPhotosViewProvider(plannerProgramId, null).overrideWith(
          (ref) async =>
              (value: plannerPhotos, snapshotAt: null, snapshotExpiresAt: null),
        ),
        programPhotosViewProvider(plannerProgramId, 'haldi').overrideWith((
          ref,
        ) async {
          reads++;
          if (reads == 1) throw _failure;
          return (
            value: ProgramPhotos(
              programId: plannerProgramId,
              functionId: 'haldi',
              coverUrl: null,
              albums: plannerPhotos.albums,
              photos: const [],
            ),
            snapshotAt: null,
            snapshotExpiresAt: null,
          );
        }),
      ],
    );
    await tester.tap(_key('host-photo-album-haldi'));
    await tester.pump();
    // The tiles stay while the album is on its way.
    expect(_key('host-photo-album-sangeet'), findsOneWidget);
    expect(_key('host-photos-first'), findsNothing);
    await tester.pump();
    expect(find.text('We couldn’t load photos'), findsOneWidget);
    expect(_key('host-photo-album-sangeet'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(reads, 2);
    expect(_key('host-photos-first'), findsOneWidget);
  });

  testWidgets('inbox: another tab keeps the page and its counts', (
    tester,
  ) async {
    final handled = Completer<ProgramWhatsappInbox>();
    await _pumpScreen(
      tester,
      const HostProgramInboxScreen(programId: plannerProgramId),
      [
        programWhatsappInboxProvider(
          plannerProgramId,
          ProgramWhatsappFilter.needsYou,
        ).overrideWith(
          (ref) async => (
            value: plannerWhatsappInbox,
            snapshotAt: null,
            snapshotExpiresAt: null,
          ),
        ),
        programWhatsappInboxProvider(
          plannerProgramId,
          ProgramWhatsappFilter.handled,
        ).overrideWith(
          (ref) async => (
            value: await handled.future,
            snapshotAt: null,
            snapshotExpiresAt: null,
          ),
        ),
        programCannedRepliesProvider(plannerProgramId).overrideWith(
          (ref) async => (
            value: plannerCannedReplies,
            snapshotAt: null,
            snapshotExpiresAt: null,
          ),
        ),
      ],
    );
    await tester.tap(find.text('Handled 31'));
    await tester.pump();
    expect(find.text('Needs you 4'), findsOneWidget);
    expect(find.text('Handled 31'), findsOneWidget);
    expect(findByTooltip('Back to the program'), findsOneWidget);
    expect(find.text('Nothing handled yet'), findsNothing);
    handled.completeError(_failure);
    await pumpFeatureUi(tester);
    expect(find.text('We couldn’t load messages'), findsOneWidget);
    expect(find.text('Needs you 4'), findsOneWidget);
  });

  testWidgets('a link to importing a file opens the picker once', (
    tester,
  ) async {
    final files = _Files();
    final router = GoRouter(
      initialLocation: '/import?$hostProgramImportFrom=$hostProgramImportFile',
      routes: [
        GoRoute(
          path: '/import',
          builder: (_, _) =>
              const HostProgramImportScreen(programId: plannerProgramId),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostRosterFileServiceProvider.overrideWithValue(files),
          hostProgramControllerProvider(
            plannerProgramId,
          ).overrideWithValue(const HostProgramState.loading()),
          hostProgramImportCanDetachProvider(
            plannerProgramId,
          ).overrideWithValue(false),
        ],
        child: MaterialApp.router(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(files.asked, 1);
    expect(tester.takeException(), isNull);
  });
}

class _Files extends Fake implements HostRosterFileService {
  int asked = 0;

  @override
  Future<PickedHostRosterFile?> pickRosterFile() async {
    asked++;
    return null;
  }
}
