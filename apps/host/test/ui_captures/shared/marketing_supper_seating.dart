// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// The room at Supper for Twelve: twelve guests at two tables, drawn from a
// saved layout, so the live console shows its Room view on a phone.

import 'package:catch_formats/domain/event_success_playbooks/modules.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter/widgets.dart';

import 'marketing_vertical_live.dart';

final _night = marketingVerticalNights['supper-clubs']!;

/// Who sits where, table by table.
const _tables = [
  ['Anika', 'Dev', 'Meera', 'Rohan', 'Tara', 'Sam'],
  ['Aanya', 'Kabir', 'Rhea', 'Neel', 'Zoya', 'Arjun'],
];

final _layout = EventSuccessLayout(
  layoutId: 'marketing-supper-two-tables',
  label: 'Two long tables',
  units: [
    for (final (index, _) in _tables.indexed)
      EventSuccessLayoutUnit(
        id: 'table-${index + 1}',
        label: 'Table ${index + 1}',
        shape: EventSuccessLayoutShape.rect,
        capacity: 6,
        gridX: 0,
        gridY: index,
        order: index + 1,
      ),
  ],
);

String _uid(String name) => 'supper-${name.toLowerCase()}';

final _seats = [
  for (final (table, names) in _tables.indexed)
    for (final name in names)
      EventSuccessAssignment(
        id: '${_night.id}_micro_pods_${_uid(name)}',
        eventId: _night.id,
        organizerId: HostOperationsFixtures.primaryOrganizer.id,
        uid: _uid(name),
        moduleId: EventSuccessModuleCatalog.microPods.id,
        label: 'Table ${table + 1}',
        displayTitle: name,
        peerUids: [
          for (final peer in names)
            if (peer != name) _uid(peer),
        ],
        unitKind: 'tables',
        unitIndex: table,
        unitLabel: 'Table ${table + 1}',
        layoutUnitId: 'table-${table + 1}',
        confirmedLayoutUnitId: 'table-${table + 1}',
        source: 'capture',
        createdAt: _night.doors,
        updatedAt: _night.doors,
      ),
];

List<Object> marketingSupperSeatingOverrides() => [
  ..._night.overrides,
  hostLiveRoomMapProvider(_night.event).overrideWithValue(
    CatchAsyncState.data(
      HostLiveRoomMap(
        layout: _layout,
        assignments: _seats,
        revision: 3,
        profiles: [
          for (final name in _tables.expand((names) => names))
            PublicProfile(
              uid: _uid(name),
              name: name,
              age: 30,
              gender: Gender.woman,
              city: 'Mumbai',
            ),
        ],
      ),
    ),
  ),
];

Widget marketingSupperSeatingCapture() => HostLiveScreen(
  organizer: HostOperationsFixtures.primaryOrganizer,
  event: _night.event,
  onBack: () {},
  onOpenGuests: () {},
  initialView: HostLiveView.room,
  now: _night.now,
);
