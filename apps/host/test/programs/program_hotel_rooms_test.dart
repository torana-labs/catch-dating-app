import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_hotel_rooms_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, Object?> _roomsData() => {
  'programId': 'program',
  'hotelId': 'hotel',
  'hotelName': 'Harbourview Palace',
  'generatedAtMillis': DateTime(2026).millisecondsSinceEpoch,
  'accessExpiresAtMillis': null,
  'roomBlocks': [
    {
      'roomBlockId': 'blk_bride',
      'label': 'Bride family',
      'roomType': 'Suite',
      'totalRooms': 2,
      'assignedCount': 1,
      'remainingRooms': 1,
      'heldForGroupIds': ['grp_bride'],
      'startsAtMillis': DateTime(2026, 2, 14).millisecondsSinceEpoch,
      'endsAtMillis': DateTime(2026, 2, 16).millisecondsSinceEpoch,
    },
  ],
  'stays': [
    {
      'stayId': 'stay_1',
      'guestId': 'g_1',
      'guestDisplayName': 'Nisha Rao',
      'roomBlockId': 'blk_bride',
      'roomLabel': '512',
      'status': 'confirmed',
      'startsAtMillis': DateTime(2026, 2, 14).millisecondsSinceEpoch,
      'endsAtMillis': DateTime(2026, 2, 16).millisecondsSinceEpoch,
      'roomReadyAtMillis': null,
      'hotelArrivedAtMillis': null,
      'revision': 1,
    },
  ],
  'unplacedGuests': [
    {
      'guestId': 'g_2',
      'displayName': 'Vikram Rao',
      'suggestedRoomBlockId': 'blk_bride',
    },
  ],
};

class _Repository extends Fake implements ProgramWorkRepository {
  Map<String, Object?> data = _roomsData();
  final stays = <String>[];
  (String?, String?, ProgramStayStatus?) lastAssignment = (null, null, null);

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
    stays.add(stayId ?? 'new-stay');
    lastAssignment = (roomBlockId, roomLabel, status);
    return const ProgramMutationResult(
      entityId: 'stay_new',
      revision: 1,
      alreadyApplied: false,
    );
  }
}

Future<void> _pumpSubject(WidgetTester tester, _Repository repository) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('account')),
        programReadSnapshotStoreProvider.overrideWithValue(
          emptyProgramSnapshots(),
        ),
        programWorkRepositoryProvider.overrideWithValue(repository),
        programHotelRoomsProvider('program', 'hotel').overrideWith(
          (ref) =>
              Stream.value(ProgramHotelRooms.fromCallableData(repository.data)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ProgramHotelRoomsScreen(
          programId: 'program',
          hotelId: 'hotel',
        ),
      ),
    ),
  );
}

final _roomNumber = find.descendant(
  of: find.byKey(const ValueKey('stay-room')),
  matching: find.byType(EditableText),
);

void main() {
  test('room board payload requires its explicit collections', () {
    for (final field in ['roomBlocks', 'stays', 'unplacedGuests']) {
      final data = _roomsData()..remove(field);
      expect(
        () => ProgramHotelRooms.fromCallableData(data),
        throwsFormatException,
      );
    }
  });

  testWidgets('room board renders blocks, stays, and the unplaced queue', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await _pumpSubject(tester, repository);
    await pumpFeatureUi(tester);
    expect(find.text('Needs a room'), findsOneWidget);
    expect(find.text('Vikram Rao'), findsOneWidget);
    expect(find.text('Fits: Bride family'), findsOneWidget);
    expect(find.text('Nisha Rao'), findsOneWidget);
    expect(find.text('Room 512 · Bride family'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('Bride family · Suite'), findsOneWidget);
    expect(
      find.text(
        '1 of 2 left · 14 Feb, 12:00 AM to 16 Feb, 12:00 AM · held for 1 group',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('assigning an unplaced guest writes a stay on the block', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await _pumpSubject(tester, repository);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Vikram Rao'));
    await pumpFeatureUi(tester);
    await tester.enterText(_roomNumber, '514');
    await tester.tap(find.text('Give this room'));
    await pumpFeatureUi(tester);
    expect(repository.stays, ['new-stay']);
    expect(repository.lastAssignment, (
      'blk_bride',
      '514',
      ProgramStayStatus.held,
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('checked-in stays lock placement and permit checkout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    final stays = repository.data['stays']! as List;
    (stays.single as Map)['status'] = 'checkedIn';
    await _pumpSubject(tester, repository);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Nisha Rao'));
    await pumpFeatureUi(tester);
    expect(tester.widget<EditableText>(_roomNumber).readOnly, isTrue);
    await tester.tap(find.byKey(const ValueKey('stay-status')));
    await pumpFeatureUi(tester);
    expect(find.text('Held'), findsNothing);
    expect(find.text('Confirmed'), findsNothing);
    expect(find.text('Canceled'), findsNothing);
    await tester.tap(find.text('Checked out'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Save stay'));
    await pumpFeatureUi(tester);
    expect(repository.lastAssignment, (
      'blk_bride',
      '512',
      ProgramStayStatus.checkedOut,
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a search finds a guest by their room', (tester) async {
    await _pumpSubject(tester, _Repository());
    await pumpFeatureUi(tester);
    await tester.enterText(find.byType(EditableText), '512');
    await pumpFeatureUi(tester);
    expect(find.text('Nisha Rao'), findsOneWidget);
    expect(find.text('Vikram Rao'), findsNothing);
  });

  testWidgets('empty board renders inline empty states', (tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository()
      ..data = (_roomsData()
        ..['roomBlocks'] = const []
        ..['stays'] = const []
        ..['unplacedGuests'] = const []);
    await _pumpSubject(tester, repository);
    await pumpFeatureUi(tester);
    expect(find.text('Everyone coming here has a room.'), findsOneWidget);
    expect(find.text('Nobody is staying here yet.'), findsOneWidget);
    expect(
      find.text('No rooms held. Give each guest a room one by one.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
