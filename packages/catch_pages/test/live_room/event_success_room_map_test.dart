import 'dart:async';

import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('attendee map is read-only and lists each unit as a tile', (
    tester,
  ) async {
    await _pumpMap(tester, assignments: [_assignment()]);

    expect(find.text('Room map'), findsOneWidget);
    // Each unit is a plain tile at full strength: label, occupants and
    // fill. Nothing is a choice on the read-only map, so nothing fades.
    for (final unitId in ['round', 'rect', 'row', 'court', 'zone']) {
      expect(tester.widget(_unit(unitId)), isA<CatchSurface>());
    }
    expect(find.byType(CatchChoiceTile), findsNothing);
    expect(_unitText('round', 'Guest one'), findsOneWidget);
    expect(_unitText('round', '1 of 4'), findsOneWidget);
    expect(_unitText('zone', '0 of 4'), findsOneWidget);
    expect(
      tester
          .widgetList<CatchSurface>(find.byType(CatchSurface))
          .every((surface) => surface.onPress == null),
      isTrue,
    );
    expect(find.text('Choose a guest, then where they go.'), findsNothing);
    expect(find.text('Confirm they’re here'), findsNothing);
    expect(find.byType(Draggable<String>), findsNothing);
  });

  testWidgets('a guest\'s map marks their own place and claims nothing about '
      'the others', (tester) async {
    await _pumpMap(tester, assignments: [_assignment()], viewerUid: 'user-1');

    expect(find.text('1 · You'), findsOneWidget);
    final own = tester.widget<CatchSurface>(
      find.byKey(const ValueKey('event_success.room.unit.round')),
    );
    expect(own.block, CatchSurfaceBlock.spotlight);
    // Only the guest's own seat is known here, so no other table is "Open".
    expect(find.text('Empty'), findsNothing);
    expect(find.textContaining(' of 4'), findsNothing);
  });

  testWidgets('a unit counts the attendees the Host confirmed are there', (
    tester,
  ) async {
    await _pumpMap(
      tester,
      assignments: [_assignment(confirmedLayoutUnitId: 'round')],
    );

    expect(_unitText('round', '1 of 4 · 1 confirmed'), findsOneWidget);
    expect(_unitText('zone', '0 of 4'), findsOneWidget);
  });

  testWidgets('only the guest who stands out has a badge', (tester) async {
    Future<void> show(List<EventSuccessAssignment> assignments) => _pumpMap(
      tester,
      assignments: assignments,
      onPreview: (_) async => const [],
      onReassign: (_, _, _) async {},
    );
    // Before the host confirms anyone, nobody stands out.
    await show([_assignment()]);
    expect(find.text('Not confirmed'), findsNothing);
    await show([
      _assignment(confirmedLayoutUnitId: 'round'),
      _assignment(uid: 'user-2'),
    ]);
    expect(find.text('Not confirmed'), findsOneWidget);
    expect(find.text('Confirmed'), findsNothing);
  });

  testWidgets('tap placement exposes every outcome without precision drag', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    String? reassignedUnitId;
    EventSuccessSpatialScope? reassignedScope;
    var confirmed = false;
    var released = false;

    await _pumpMap(
      tester,
      assignments: [_assignment()],
      onPreview: (_) async => const [
        EventSuccessSpatialDestination(
          unitId: 'round',
          valid: false,
          reason: EventSuccessSpatialDestinationReason.declaredConstraint,
          recommendedScope: null,
        ),
        EventSuccessSpatialDestination(
          unitId: 'rect',
          valid: false,
          reason: EventSuccessSpatialDestinationReason.capacity,
          recommendedScope: null,
        ),
        EventSuccessSpatialDestination(
          unitId: 'row',
          valid: false,
          reason: EventSuccessSpatialDestinationReason.safetyKeepApart,
          recommendedScope: null,
        ),
        EventSuccessSpatialDestination(
          unitId: 'court',
          valid: false,
          reason: EventSuccessSpatialDestinationReason.declaredConstraint,
          recommendedScope: null,
        ),
        EventSuccessSpatialDestination(
          unitId: 'zone',
          valid: true,
          reason: null,
          recommendedScope: EventSuccessSpatialScope.pinned,
        ),
      ],
      onReassign: (_, unitId, scope) async {
        reassignedUnitId = unitId;
        reassignedScope = scope;
      },
      onConfirm: (_) async => confirmed = true,
      onRelease: (_) async => released = true,
    );

    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();

    // Invalid destinations say why as text on the tile, without hover, and
    // take no tap.
    expect(findByTooltip('There’s no room left here.'), findsNothing);
    expect(_unitText('rect', 'There’s no room left here.'), findsOneWidget);
    expect(
      _unitText(
        'row',
        'This would put people together who need to be kept apart.',
      ),
      findsOneWidget,
    );
    expect(_unitTile(tester, 'rect').onTap, isNull);
    expect(_unitTile(tester, 'zone').onTap, isNotNull);
    expect(_unitTile(tester, 'zone').selected, isTrue);
    expect(find.byType(Draggable<String>), findsNothing);

    await tester.tap(findByTooltip('More'));
    await tester.pump();
    await tester.tap(find.text('Confirm they’re here'));
    await tester.pump();
    await tester.tap(findByTooltip('More'));
    await tester.pump();
    await tester.tap(find.text('Stop keeping them here'));
    await tester.pump();
    expect(confirmed, isTrue);
    expect(released, isTrue);

    await tester.tap(_unitText('zone', '5'));
    await tester.pump();
    expect(reassignedUnitId, isNull);
    expect(find.text('Move to 5'), findsOneWidget);

    await tester.tap(find.text('Move to 5'));
    await tester.pump();
    expect(reassignedUnitId, 'zone');
    expect(reassignedScope, EventSuccessSpatialScope.pinned);
  });

  testWidgets('another guest can be placed while the first is being saved', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final sent = <String>[];
    final first = Completer<void>();
    await _pumpMap(
      tester,
      assignments: [
        _assignment(),
        _assignment(uid: 'user-2', displayTitle: 'Guest two'),
      ],
      onPreview: (_) async => const [
        EventSuccessSpatialDestination(
          unitId: 'zone',
          valid: true,
          reason: null,
          recommendedScope: EventSuccessSpatialScope.pinned,
        ),
      ],
      onReassign: (assignment, _, _) {
        sent.add(assignment.uid);
        return assignment.uid == 'user-1' ? first.future : Future.value();
      },
    );
    Future<void> move(String guest) async {
      await tester.tap(_attendeeRow(guest));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.textContaining('Move to '));
      await tester.tap(find.textContaining('Move to '));
      await tester.pump();
    }

    await move('Guest one');
    await tester.tap(_attendeeRow('Guest two'));
    await tester.pump();
    expect(sent, ['user-1']);
    // What is free for the second depends on the first: read once it is saved.
    first.complete();
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.textContaining('Move to '));
    await tester.tap(find.textContaining('Move to '));
    await tester.pump();
    expect(sent, ['user-1', 'user-2']);
  });

  testWidgets('a table chosen before the places are read stays chosen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final places = Completer<List<EventSuccessSpatialDestination>>();
    final sent = <(String, EventSuccessSpatialScope)>[];
    await _pumpMap(
      tester,
      assignments: [_assignment()],
      onPreview: (_) => places.future,
      onReassign: (_, unit, scope) async => sent.add((unit, scope)),
    );
    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();
    final court = find.byKey(
      const ValueKey<String>('event_success.room.unit.court'),
    );
    await tester.ensureVisible(court);
    await tester.tap(court);
    await tester.pump();
    await tester.ensureVisible(find.text('This round'));
    await tester.tap(find.text('This round'));
    await tester.pump();
    places.complete([
      for (final unit in ['zone', 'court'])
        EventSuccessSpatialDestination(
          unitId: unit,
          valid: true,
          reason: null,
          recommendedScope: EventSuccessSpatialScope.pinned,
        ),
    ]);
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.textContaining('Move to '));
    await tester.tap(find.textContaining('Move to '));
    await tester.pump();
    expect(sent, [('court', EventSuccessSpatialScope.thisRound)]);
  });

  testWidgets('a move that failed names its guest until they are moved', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await _pumpMap(
      tester,
      assignments: [
        _assignment(),
        _assignment(uid: 'user-2', displayTitle: 'Guest two'),
      ],
      onPreview: (_) async => const [
        EventSuccessSpatialDestination(
          unitId: 'zone',
          valid: true,
          reason: null,
          recommendedScope: EventSuccessSpatialScope.pinned,
        ),
      ],
      onReassign: (assignment, _, _) async {
        if (assignment.uid == 'user-1') throw StateError('refused');
      },
    );
    for (final guest in ['Guest one', 'Guest two']) {
      await tester.ensureVisible(_attendeeRow(guest));
      await tester.tap(_attendeeRow(guest));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.textContaining('Move to '));
      await tester.tap(find.textContaining('Move to '));
      await tester.pump();
      await tester.pump();
    }
    expect(find.text('Guest one’s place wasn’t saved'), findsOneWidget);
    expect(find.text('Guest two’s place wasn’t saved'), findsNothing);
  });

  testWidgets('a guest picked again while their places load keeps them', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final places = <Completer<List<EventSuccessSpatialDestination>>>[];
    await _pumpMap(
      tester,
      assignments: [_assignment()],
      onPreview: (_) {
        places.add(Completer());
        return places.last.future;
      },
      onReassign: (_, _, _) async {},
    );
    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();
    // Past the guard against one press counted twice.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      if (i < places.length) {
        places[i].complete(const [
          EventSuccessSpatialDestination(
            unitId: 'zone',
            valid: true,
            reason: null,
            recommendedScope: EventSuccessSpatialScope.pinned,
          ),
        ]);
      }
      await tester.pump();
      await tester.pump();
    }
    expect(find.textContaining('Move to '), findsOneWidget);
  });

  testWidgets('large Host surfaces add drag without replacing tap controls', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await _pumpMap(
      tester,
      assignments: [_assignment()],
      onPreview: (_) async => const [
        EventSuccessSpatialDestination(
          unitId: 'zone',
          valid: true,
          reason: null,
          recommendedScope: EventSuccessSpatialScope.pinned,
        ),
      ],
      onReassign: (_, _, _) async {},
    );
    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();

    expect(find.byType(Draggable<String>), findsOneWidget);
    expect(_unitText('zone', '5'), findsOneWidget);
    // Wide: the units run four to a row, so the fifth starts the next one.
    final first = tester.getTopLeft(_unit('round'));
    expect(tester.getTopLeft(_unit('court')).dy, first.dy);
    expect(tester.getTopLeft(_unit('zone')).dy, greaterThan(first.dy));
    expect(
      find.text(
        'On larger screens you can also drag people. Tapping always works.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a phone at twice the text size lays the tiles out two a row', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pumpMap(
      tester,
      assignments: [_assignment()],
      onPreview: (_) async => const [
        EventSuccessSpatialDestination(
          unitId: 'row',
          valid: false,
          reason: EventSuccessSpatialDestinationReason.safetyKeepApart,
          recommendedScope: null,
        ),
      ],
      onReassign: (_, _, _) async {},
    );
    await tester.tap(_attendeeRow('Guest one'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      _unitText(
        'row',
        'This would put people together who need to be kept apart.',
      ),
      findsOneWidget,
    );
    final first = tester.getTopLeft(_unit('round'));
    expect(tester.getTopLeft(_unit('rect')).dy, first.dy);
    expect(tester.getTopLeft(_unit('row')).dy, greaterThan(first.dy));
  });
}

Finder _unit(String unitId) =>
    find.byKey(ValueKey<String>('event_success.room.unit.$unitId'));

Finder _unitText(String unitId, String text) =>
    find.descendant(of: _unit(unitId), matching: find.text(text));

CatchChoiceTile _unitTile(WidgetTester tester, String unitId) =>
    tester.widget<CatchChoiceTile>(_unit(unitId));

Finder _attendeeRow(String name) => find.descendant(
  of: find.byType(EventSuccessAttendeeSpatialRow),
  matching: find.text(name),
);

Future<void> _pumpMap(
  WidgetTester tester, {
  required List<EventSuccessAssignment> assignments,
  EventSuccessSpatialPreview? onPreview,
  EventSuccessSpatialReassign? onReassign,
  Future<void> Function(EventSuccessAssignment assignment)? onConfirm,
  Future<void> Function(EventSuccessAssignment assignment)? onRelease,
  String? viewerUid,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: SingleChildScrollView(
        child: EventSuccessRoomMap(
          layout: _layout,
          assignments: assignments,
          onPreview: onPreview,
          onReassign: onReassign,
          onConfirmPosition: onConfirm,
          onReleasePinned: onRelease,
          viewerUid: viewerUid,
        ),
      ),
    ),
  ),
);

const _layout = EventSuccessLayout(
  layoutId: 'layout-1',
  label: 'Main room',
  units: [
    EventSuccessLayoutUnit(
      id: 'round',
      label: '1',
      shape: EventSuccessLayoutShape.round,
      capacity: 4,
      gridX: 0,
      gridY: 0,
      order: 1,
    ),
    EventSuccessLayoutUnit(
      id: 'rect',
      label: '2',
      shape: EventSuccessLayoutShape.rect,
      capacity: 4,
      gridX: 1,
      gridY: 0,
      order: 2,
    ),
    EventSuccessLayoutUnit(
      id: 'row',
      label: '3',
      shape: EventSuccessLayoutShape.row,
      capacity: 4,
      gridX: 2,
      gridY: 0,
      order: 3,
    ),
    EventSuccessLayoutUnit(
      id: 'court',
      label: '4',
      shape: EventSuccessLayoutShape.court,
      capacity: 4,
      gridX: 0,
      gridY: 1,
      order: 4,
    ),
    EventSuccessLayoutUnit(
      id: 'zone',
      label: '5',
      shape: EventSuccessLayoutShape.zone,
      capacity: 4,
      gridX: 2,
      gridY: 1,
      order: 5,
    ),
  ],
);

EventSuccessAssignment _assignment({
  String? confirmedLayoutUnitId,
  String uid = 'user-1',
  String displayTitle = 'Guest one',
}) => EventSuccessAssignment(
  id: 'event-1_micro_pods_$uid',
  eventId: 'event-1',
  organizerId: 'club-1',
  uid: uid,
  moduleId: 'micro_pods',
  label: 'Pod A',
  displayTitle: displayTitle,
  peerUids: const [],
  unitKind: 'pods',
  unitIndex: 0,
  layoutUnitId: 'round',
  confirmedLayoutUnitId: confirmedLayoutUnitId,
  source: 'server_v1',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);
