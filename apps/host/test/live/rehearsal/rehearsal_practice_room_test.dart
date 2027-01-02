import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_room_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _names = ['Maya', 'Dev', 'Rhea', 'Tara', 'Kabir', 'Meher'];

/// Six guests at tables of four: four at the first, two at the second.
/// Meher is kept apart from [apartFrom].
EventRehearsalBootstrap _room({
  String status = 'running',
  String? apartFrom,
  int second = 2,
  int movesBefore = 0,
}) {
  final wire = practiceBootstrap(
    status: status,
    actors: [
      for (final (index, name) in _names.indexed)
        {
          ...practiceActor(),
          'actorId': 'actor-0${index + 1}',
          'displayName': name,
          'status': 'present',
          'layoutUnitId': index < _names.length - second
              ? 'table-1'
              : 'table-2',
          if (index == 5 && apartFrom != null) 'keepApartActorIds': [apartFrom],
        },
    ],
  );
  final session = wire['session']! as Map;
  session['actorCount'] = _names.length;
  session['runtimeRevision'] =
      (session['runtimeRevision'] as int) + movesBefore;
  return EventRehearsalBootstrap.fromCallableData(wire);
}

class _Repository extends Fake implements EventRehearsalRepository {
  final moves = <(String, EventRehearsalSpatialAction, String?, String?)>[];
  final revisions = <int>[];

  @override
  Future<EventRehearsalBootstrap> controlSpatial({
    required EventRehearsalSession session,
    required String clientActionId,
    required String actorId,
    required EventRehearsalSpatialAction action,
    String? destinationUnitId,
    EventRehearsalSpatialScope? scope,
  }) async {
    moves.add((actorId, action, destinationUnitId, scope?.name));
    revisions.add(session.runtimeRevision);
    return _room(movesBefore: moves.length);
  }
}

Future<_Repository> _pump(
  WidgetTester tester,
  EventRehearsalBootstrap room,
) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = _Repository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        eventRehearsalRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: EventRehearsalRoomSection(rehearsal: room),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return repository;
}

Finder _row(String actorId) => find.byWidgetPredicate(
  (widget) =>
      widget is EventSuccessAttendeeSpatialRow &&
      widget.assignment.uid == actorId,
);

Finder _table(int number) =>
    find.byKey(ValueKey('event_success.room.unit.table-$number'));

void main() {
  setUpAll(loadCatchTestFonts);

  test('there are seats once a practice is under way with two tables', () {
    expect(rehearsalHasRoom(_room()), isTrue);
    expect(rehearsalHasRoom(_room(status: 'paused')), isTrue);
    expect(rehearsalHasRoom(_room(status: 'complete')), isFalse);
    expect(rehearsalHasRoom(_room(second: 0)), isFalse);
  });

  testWidgets('a practice guest moves to a table with room', (tester) async {
    final repository = await _pump(tester, _room());
    // The row names the table, not its id.
    expect(find.text('table-1'), findsNothing);
    await tester.tap(_row('actor-01'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Move to Table 2'));
    await pumpFeatureUi(tester);
    expect(repository.moves, [
      ('actor-01', EventRehearsalSpatialAction.reassign, 'table-2', 'pinned'),
    ]);
  });

  testWidgets('a second move goes by what the first one left', (tester) async {
    final repository = await _pump(tester, _room());
    for (final guest in ['actor-01', 'actor-02']) {
      await tester.tap(_row(guest));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Move to Table 2'));
      await pumpFeatureUi(tester);
    }
    final [first, second] = repository.revisions;
    expect(second, first + 1);
  });

  testWidgets('a full table and one with someone kept apart are refused', (
    tester,
  ) async {
    // Meher sits at table 2; table 1 is full and seats Maya.
    var repository = await _pump(tester, _room());
    await tester.tap(_row('actor-06'));
    await pumpFeatureUi(tester);
    expect(tester.widget<CatchChoiceTile>(_table(1)).onTap, isNull);

    await tester.pumpWidget(const SizedBox());
    repository = await _pump(tester, _room(second: 3, apartFrom: 'actor-01'));
    await tester.tap(_row('actor-06'));
    await pumpFeatureUi(tester);
    expect(tester.widget<CatchChoiceTile>(_table(1)).onTap, isNull);
    expect(repository.moves, isEmpty);
  });
}
