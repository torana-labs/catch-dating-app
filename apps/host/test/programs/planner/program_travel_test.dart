import 'dart:async';

import 'package:catch_host_app/programs/planner/program_rooms_screen.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_room_block_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_access_view.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';

void main() {
  group('arrivals', () {
    testWidgets('one flight for two guests saves both, in one car', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, _travel);
      await _tap(tester, _addTo('Arrivals by day'));
      expect(_saveButton(tester, 'host-program-journey-save'), isNull);
      await _search(tester, 'mehra');
      await _tap(tester, _key('host-program-journey-guest-raj'));
      await _tap(tester, _key('host-program-journey-guest-neha'));
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        '6e 2134',
      );
      await pumpFeatureUi(tester);
      await _chooseHotel(tester);
      await _tap(tester, _key('host-program-journey-save'));

      expect(server.added.map((leg) => leg.guestId), ['neha', 'raj']);
      expect(server.added.map((leg) => leg.flight), ['6E2134', '6E2134']);
      expect(server.added.map((leg) => leg.hotelId), ['haveli', 'haveli']);
      expect(server.added.map((leg) => leg.passengers), [1, 1]);
      expect(server.cars, [
        ['leg-neha', 'leg-raj'],
      ]);
    });

    testWidgets('a guest that was not saved is named', (tester) async {
      final server = _Server()..refuse = 'neha';
      await _pump(tester, server, _travel);
      await _tap(tester, _addTo('Arrivals by day'));
      await _search(tester, 'mehra');
      await _tap(tester, _key('host-program-journey-guest-raj'));
      await _tap(tester, _key('host-program-journey-guest-neha'));
      await _chooseHotel(tester);
      await _tap(tester, _key('host-program-journey-save'));

      expect(server.added.map((leg) => leg.guestId), ['raj']);
      expect(server.cars, isEmpty);
      await _staysUnder(
        tester,
        'Arrivals by day',
        'Not saved for Neha Mehra. Add them again.',
      );
    });

    testWidgets('a journey that needs a look opens to be put right', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, _travel);
      await _tap(tester, _key('host-programme-travel-need-l5'));
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        'flight ten',
      );
      await pumpFeatureUi(tester);
      expect(
        find.text('Use the airline code and number, such as 6E 2134'),
        findsOneWidget,
      );
      expect(_saveButton(tester, 'host-program-journey-save'), isNull);
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        'AI 471',
      );
      await pumpFeatureUi(tester);
      await _tap(tester, _key('host-program-journey-save'));
      expect(server.changed.single.legId, 'l5');
      expect(server.changed.single.flight, 'AI471');
    });

    testWidgets('a day without its time says what is missing', (tester) async {
      await _pump(tester, _Server(), _travel);
      await _tap(tester, _key('host-programme-travel-need-l5'));
      CatchDateField day() =>
          tester.widget(_key('host-program-journey-day')) as CatchDateField;
      CatchTimeField time() =>
          tester.widget(_key('host-program-journey-time')) as CatchTimeField;
      day().onChanged!(DateTime(2026, 12, 11));
      time().onChanged!(null);
      await pumpFeatureUi(tester);
      expect(time().help, 'Add the time too, or take the day out.');
      expect(_saveButton(tester, 'host-program-journey-save'), isNull);

      day().onChanged!(null);
      await pumpFeatureUi(tester);
      expect(time().help, isNull);
      expect(_saveButton(tester, 'host-program-journey-save'), isNotNull);
    });

    testWidgets('a journey changed by someone else says so', (tester) async {
      final server = _Server()..stale = true;
      await _pump(tester, server, _travel);
      await _tap(tester, _key('host-programme-travel-need-l5'));
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        'AI 471',
      );
      await pumpFeatureUi(tester);
      await _tap(tester, _key('host-program-journey-save'));

      expect(server.changed, isEmpty);
      await _staysUnder(
        tester,
        'Needs you',
        'This changed since you opened it. Open it again, then save.',
      );
    });

    testWidgets('a day lists who lands, and opens their journey', (
      tester,
    ) async {
      await _pump(tester, _Server(), _travel);
      await _tap(
        tester,
        _key(
          'host-programme-travel-day-${DateTime(2026, 12, 11).toIso8601String()}',
        ),
      );
      expect(_key('host-program-arrival-l1'), findsOneWidget);
      expect(_key('host-program-arrival-l6'), findsNothing);
      await _tap(tester, _key('host-program-arrival-l1'));
      expect(find.byType(HostProgramJourneySheet), findsOneWidget);
    });

    testWidgets('someone sharing a car leaves it before their pickup changes', (
      tester,
    ) async {
      HostProgramJourneyDraft? draft;
      await _pump(
        tester,
        _Server(),
        _Opens(
          (context) async =>
              draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
                context: context,
                builder: (_) => HostProgramJourneySheet(
                  firstDay: DateTime(2026, 12, 11),
                  pickupPoints: plannerState.detail!.pickupPoints,
                  hotels: plannerState.detail!.hotels,
                  journey: _sharing,
                ),
              ),
        ),
      );
      await _tap(tester, find.text('Open'));
      expect(_key('host-program-journey-hotel'), findsNothing);
      await _tap(tester, _key('host-program-journey-leave-car'));
      expect(draft?.leaveCar, isTrue);
    });
  });

  group('departures', () {
    testWidgets('a couple leaves their hotel for one flight, in one car', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, _travel);
      await _tap(tester, _addTo('Departures by day'));
      expect(find.text('International flight'), findsNothing);
      await _search(tester, 'mehra');
      await _tap(tester, _key('host-program-journey-guest-raj'));
      await _tap(tester, _key('host-program-journey-guest-neha'));
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        'ai 472',
      );
      await pumpFeatureUi(tester);
      await _chooseHotel(tester);
      await _tap(tester, _key('host-program-journey-save'));

      expect(server.kinds, ['outbound', 'outbound']);
      expect(server.added.map((leg) => leg.guestId), ['neha', 'raj']);
      expect(server.added.map((leg) => leg.flight), ['AI472', 'AI472']);
      expect(server.added.map((leg) => leg.hotelId), ['haveli', 'haveli']);
    });

    testWidgets('a day opens a departure to change; one who left stays', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, _travel);
      await _tap(
        tester,
        _key(
          'host-programme-travel-leaving-'
          '${DateTime(2026, 12, 15).toIso8601String()}',
        ),
      );
      await _tap(tester, _key('host-program-departure-d2'));
      expect(find.byType(HostProgramJourneySheet), findsNothing);
      await _tap(tester, _key('host-program-departure-d1'));
      await tester.enterText(
        find.descendant(
          of: _key('host-program-journey-flight'),
          matching: find.byType(EditableText),
        ),
        'UK 612',
      );
      await pumpFeatureUi(tester);
      await _tap(tester, _key('host-program-journey-save'));
      expect(server.changed.single.legId, 'd1');
      expect(server.changed.single.flight, 'UK612');
    });
  });

  group('links', () {
    testWidgets('a car company is sent its run sheet', (tester) async {
      final server = _Server();
      await _pump(tester, server, _travel);
      await _tap(tester, _key('host-programme-vendor-shree'));
      await _tap(tester, _key('host-program-vendor-share'));
      expect(server.links, [(ProgramWebLinkKind.vendorRunSheet, 'shree')]);
      expect(server.shared, [_url('runsheet')]);
    });

    testWidgets('a driver is sent the trip', (tester) async {
      final server = _Server();
      await _pump(
        tester,
        server,
        const HostProgramTripsScreen(programId: plannerProgramId),
      );
      await _tap(tester, _key('host-programme-trip-T-045'));
      await _tap(tester, _key('host-programme-trip-share'));
      expect(server.links, [(ProgramWebLinkKind.driverTrip, 'T-045')]);
      expect(server.shared, [_url('trip')]);
    });
  });

  group('rooms', () {
    testWidgets('a planner holds rooms at the hotel', (tester) async {
      final server = _Server();
      await _pump(tester, server, _rooms);
      await _tap(tester, _addTo('Rooms held'));
      expect(_saveButton(tester, 'host-program-room-block-save'), isNull);
      await tester.enterText(
        find.descendant(
          of: _key('host-program-room-block-name'),
          matching: find.byType(EditableText),
        ),
        'Garden wing',
      );
      await pumpFeatureUi(tester);
      await _tap(tester, _key('host-program-room-block-save'));
      final block = server.blocks.single;
      expect(block.label, 'Garden wing');
      expect(block.hotelId, 'haveli');
      expect(block.existing, isNull);
      expect(block.endsAt.isAfter(block.startsAt), isTrue);
    });

    testWidgets('changing a block keeps what was not touched', (tester) async {
      HostProgramRoomBlockDraft? draft;
      final block = plannerRooms.blocks.firstWhere(
        (block) => block.roomBlockId == 'ground',
      );
      await _pump(
        tester,
        _Server(),
        _Opens(
          (context) async =>
              draft = await showCatchBottomSheet<HostProgramRoomBlockDraft>(
                context: context,
                builder: (_) => HostProgramRoomBlockSheet(
                  firstDay: DateTime(2026, 12, 11),
                  lastDay: DateTime(2026, 12, 14),
                  groups: const [],
                  block: block,
                ),
              ),
        ),
      );
      await _tap(tester, find.text('Open'));
      await _tap(tester, _key('host-program-room-block-save'));
      expect(draft?.label, block.label);
      expect(draft?.roomType, block.roomType);
      expect(draft?.totalRooms, block.totalRooms);
      expect(draft?.startsAt, block.startsAt);
      expect(draft?.endsAt, block.endsAt);
    });

    testWidgets('a block opens from its row and saves with its revision', (
      tester,
    ) async {
      final server = _Server();
      await _pump(tester, server, _rooms);
      await _tap(tester, _key('host-program-rooms-edit-second'));
      await _tap(tester, _key('host-program-room-block-save'));
      final block = server.blocks.single;
      expect(block.existing?.roomBlockId, 'second');
      expect(block.existing?.revision, 3);
    });

    testWidgets('the porters are sent the hamper list', (tester) async {
      final server = _Server();
      await _pump(tester, server, _rooms);
      await _tap(tester, _key('host-program-rooms-hampers'));
      expect(server.links, [(ProgramWebLinkKind.hamperPorter, 'haveli')]);
      expect(server.shared, [_url('hampers')]);
    });

    testWidgets('a guest who could not be placed is named once their page is '
        'left', (tester) async {
      final server = _Server()..placing = Completer<void>();
      await _pump(tester, server, _rooms);
      await _tap(tester, _key('host-programme-waiting-priya'));
      await tester.tap(_placeIn('ground'));
      await tester.pump();
      expect(find.byType(CatchLoadingIndicator), findsOneWidget);
      await tester.tap(findByTooltip('Rooms'));
      await tester.pump();
      server.placing!.completeError(StateError('offline'));
      await pumpFeatureUi(tester);
      expect(find.text('Priya Shah wasn’t placed'), findsOneWidget);
    });

    testWidgets('a second guest is placed while the first is being saved', (
      tester,
    ) async {
      final server = _Server()..placing = Completer<void>();
      await _pump(tester, server, _rooms);
      for (final guest in ['priya', 'rohan']) {
        await _tap(tester, _key('host-programme-waiting-$guest'));
        await tester.tap(_placeIn('ground'));
        await tester.pump();
        await tester.tap(findByTooltip('Rooms'));
        await tester.pump();
      }
      expect(server.placed, ['priya', 'rohan']);
      server.placing!.complete();
      await pumpFeatureUi(tester);
    });

    testWidgets('a guest who could not be placed stays open, and the rooms say '
        'why', (tester) async {
      final server = _Server()..placing = Completer<void>();
      await _pump(tester, server, _rooms);
      await _tap(tester, _key('host-programme-waiting-priya'));
      await tester.tap(_placeIn('ground'));
      server.placing!.completeError(StateError('offline'));
      await pumpFeatureUi(tester);
      expect(
        find.descendant(
          of: _key('host-programme-block-ground'),
          matching: find.byType(CatchNotice),
        ),
        findsOneWidget,
      );
    });
  });
}

const _travel = CatchScreen(
  body: HostProgramTravelViewBody(programId: plannerProgramId),
);
const _rooms = HostProgramRoomsScreen(programId: plannerProgramId);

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

/// Two of a family riding together.
final _sharing = ArrivalsRosterRow(
  legId: 'l1',
  guestId: 'neha',
  partyId: 'party',
  guestDisplayName: 'Neha Mehra',
  partyLabel: null,
  partyGuestIds: const ['neha', 'raj'],
  passengers: 1,
  luggageUnits: 1,
  flightNumber: '6E2134',
  originIata: null,
  arrivalTerminal: null,
  flightStatus: TravelLegFlightStatus.scheduled,
  curbAt: DateTime(2026, 12, 11, 9, 5),
  curbSource: CurbSource.scheduledLanding,
  unavailableReason: null,
  readiness: TravelLegReadiness.expected,
  claimedByDisplay: null,
  claimedByMe: false,
  destinationHotelId: 'haveli',
  destinationLabel: 'Lakeview Haveli',
  requiredCapabilities: const {},
  dedicatedVehicle: false,
  revision: 3,
);

/// The Add link at the end of a section's title.
Finder _addTo(String section) => find.descendant(
  of: find.ancestor(
    of: find.text(section),
    matching: find.byType(CatchSection),
  ),
  matching: find.textContaining(RegExp('^Add')),
);

/// What went wrong is said once, under the list it was pressed in, and is still
/// there after a message over the page would have left.
Future<void> _staysUnder(
  WidgetTester tester,
  String section,
  String words,
) async {
  await pumpFeatureUiFor(tester, const Duration(seconds: 20));
  expect(
    find.descendant(
      of: find.ancestor(
        of: find.text(section),
        matching: find.byType(CatchSection),
      ),
      matching: find.text(words),
    ),
    findsOneWidget,
  );
  expect(find.text(words), findsOneWidget);
}

Finder _placeIn(String roomBlockId) => find.descendant(
  of: _key('host-programme-block-$roomBlockId'),
  matching: find.text('Place here'),
);

Finder _key(String value) => find.byKey(ValueKey<String>(value));

String _url(String page) =>
    AppConfig.publicSiteUrl.resolve('/$page/link-token').toString();

VoidCallback? _saveButton(WidgetTester tester, String key) =>
    tester.widget<CatchButton>(_key(key)).onPressed;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await pumpFeatureUi(tester);
}

Future<void> _search(WidgetTester tester, String name) async {
  await tester.enterText(
    find.descendant(
      of: _key('host-program-journey-search'),
      matching: find.byType(EditableText),
    ),
    name,
  );
  await pumpFeatureUi(tester);
}

/// Picks the first hotel unless the program has only the one.
Future<void> _chooseHotel(WidgetTester tester) async {
  if (plannerState.detail!.hotels.length == 1) return;
  await _tap(tester, _key('host-program-journey-hotel'));
  await tester.tap(find.text('Lakeview Haveli').hitTestable());
  await pumpFeatureUi(tester);
}

Future<void> _pump(WidgetTester tester, _Server server, Widget screen) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      ...plannerCaptureOverrides(access: _manager),
      programSetupRepositoryProvider.overrideWithValue(server),
      programPlannerRepositoryProvider.overrideWithValue(_Links(server)),
      programWorkRepositoryProvider.overrideWithValue(_Rooms(server)),
      externalShareControllerProvider.overrideWithValue(
        ExternalShareController((params) async {
          server.shared.add(params.text ?? '');
        }),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

class _Opens extends StatelessWidget {
  const _Opens(this.open);

  final Future<void> Function(BuildContext context) open;

  @override
  Widget build(BuildContext context) => CatchScreen(
    body: CatchButton(label: 'Open', onPressed: () => open(context)),
  );
}

typedef _Leg = ({
  String legId,
  String guestId,
  String? flight,
  String? hotelId,
  int passengers,
});

class _Server extends Fake implements ProgramSetupRepository {
  /// How placing a guest ends.
  Completer<void>? placing;
  final placed = <String>[];

  final added = <_Leg>[];
  final changed = <_Leg>[];
  final kinds = <String>[];
  final cars = <List<String>>[];
  final links = <(ProgramWebLinkKind, String)>[];
  final shared = <String>[];
  final blocks =
      <
        ({
          String label,
          String hotelId,
          ProgramRoomBlock? existing,
          DateTime startsAt,
          DateTime endsAt,
        })
      >[];

  /// The guest whose journey is turned down.
  String? refuse;

  /// Whether every journey has changed since it was opened.
  bool stale = false;

  static ProgramMutationResult _saved(String id) =>
      ProgramMutationResult(entityId: id, revision: 1, alreadyApplied: false);

  @override
  Future<ProgramMutationResult> upsertTravelLeg({
    required String programId,
    required String guestId,
    required String kind,
    String? flightNumber,
    String? carrierCode,
    String? originIata,
    String? destinationIata,
    DateTime? scheduledArrivalAt,
    bool? international,
    String? pickupPointId,
    String? destinationHotelId,
    String? destinationLabel,
    int passengers = 1,
    int luggageUnits = 0,
    List<String> requiredCapabilities = const [],
    bool dedicatedVehicle = false,
  }) async {
    if (guestId == refuse) throw StateError('refused');
    kinds.add(kind);
    added.add((
      legId: 'leg-$guestId',
      guestId: guestId,
      flight: flightNumber,
      hotelId: destinationHotelId,
      passengers: passengers,
    ));
    return _saved('leg-$guestId');
  }

  @override
  Future<ProgramMutationResult> updateArrival({
    required String programId,
    required ArrivalsRosterRow journey,
    required String? flightNumber,
    required DateTime? scheduledArrivalAt,
    required bool international,
    required String? pickupPointId,
    required String? destinationHotelId,
    required String? destinationLabel,
    required int passengers,
    required int luggageUnits,
  }) async {
    if (stale) {
      throw FirebaseFunctionsException(
        code: 'aborted',
        message: 'Record changed since you loaded it. Reload and retry.',
      );
    }
    changed.add((
      legId: journey.legId,
      guestId: journey.guestId,
      flight: flightNumber,
      hotelId: destinationHotelId,
      passengers: passengers,
    ));
    return _saved(journey.legId);
  }

  @override
  Future<ProgramMutationResult> updateDeparture({
    required String programId,
    required ProgramDepartureRow departure,
    required String? flightNumber,
    required DateTime? flightAt,
    required String? pickupPointId,
    required String hotelId,
    required int passengers,
    required int luggageUnits,
  }) async {
    changed.add((
      legId: departure.legId,
      guestId: departure.guestId,
      flight: flightNumber,
      hotelId: hotelId,
      passengers: passengers,
    ));
    return _saved(departure.legId);
  }

  @override
  Future<ProgramMutationResult> rideTogether({
    required String programId,
    required List<String> legIds,
  }) async {
    cars.add(legIds);
    return _saved('party');
  }
}

class _Links extends Fake implements ProgramPlannerRepository {
  _Links(this.server);

  final _Server server;

  @override
  Future<({String token, DateTime expiresAt})> issueWebLink({
    required String programId,
    required ProgramWebLinkKind kind,
    required String subjectId,
  }) async {
    server.links.add((kind, subjectId));
    return (token: 'link-token', expiresAt: DateTime(2026, 12, 12));
  }
}

class _Rooms extends Fake implements ProgramWorkRepository {
  _Rooms(this.server);

  final _Server server;

  @override
  Future<ProgramMutationResult> upsertStay({
    required String programId,
    required String guestId,
    required String hotelId,
    String? stayId,
    int? expectedRevision,
    String? roomBlockId,
    String? roomLabel,
    ProgramStayStatus? status,
    DateTime? startsAt,
    DateTime? endsAt,
    String? notes,
    bool? markRoomReady,
    bool? markHotelArrived,
  }) async {
    server.placed.add(guestId);
    await server.placing!.future;
    return _Server._saved('stay');
  }

  @override
  Future<ProgramMutationResult> upsertRoomBlock({
    required String programId,
    required String hotelId,
    required String label,
    required int totalRooms,
    required List<String> heldForGroupIds,
    required int maxOccupantsPerRoom,
    required DateTime startsAt,
    required DateTime endsAt,
    required String? roomType,
    ProgramRoomBlock? block,
  }) async {
    server.blocks.add((
      label: label,
      hotelId: hotelId,
      existing: block,
      startsAt: startsAt,
      endsAt: endsAt,
    ));
    return _Server._saved('block');
  }
}
