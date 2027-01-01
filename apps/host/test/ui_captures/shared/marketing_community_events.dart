// Capture fixtures for a book club's Events tab: three coming meetups with
// the places filled on each, and last month's.

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/events_controller.dart'
    show HostEventsRequest, hostEventsControllerProvider;
import 'package:catch_host_app/events/events_screen.dart'
    show HostEventsTabScreen;
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:flutter/widgets.dart';

import 'host_routed_shell_capture.dart';

final _organizer = HostOperationsFixtures.primaryOrganizer;
final _now = DateTime(2026, 10, 20, 11);

Event _meetup(
  String id,
  String name,
  DateTime start, {
  required int booked,
  required int places,
  int checkedIn = 0,
}) => buildEvent(
  id: id,
  organizerId: _organizer.id,
  name: name,
  startTime: start,
  endTime: start.add(const Duration(hours: 2)),
  capacityLimit: places,
  bookedCount: booked,
  checkedInCount: checkedIn,
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.openActivity),
);

final _meetups = HostEventsState(
  status: HostEventsStatus.ready,
  upcoming: [
    _meetup(
      'marketing-book-club',
      'Monthly Book Club',
      DateTime(2026, 10, 25, 17),
      booked: 22,
      places: 24,
    ),
    _meetup(
      'marketing-book-swap',
      'Book Swap and Coffee',
      DateTime(2026, 11, 7, 11),
      booked: 18,
      places: 30,
    ),
    _meetup(
      'marketing-poetry',
      'Poetry Evening',
      DateTime(2026, 11, 13, 19),
      booked: 9,
      places: 20,
    ),
  ],
  past: [
    _meetup(
      'marketing-book-club-last',
      'Monthly Book Club',
      DateTime(2026, 9, 27, 17),
      booked: 24,
      places: 24,
      checkedIn: 21,
    ),
  ],
);

List<Object> marketingCommunityEventsOverrides() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
  ),
  hostEventsControllerProvider(
    HostEventsRequest(organizerId: _organizer.id, now: _now),
  ).overrideWithValue(_meetups),
];

Widget marketingCommunityEventsCapture() => HostRoutedShellCapture(
  initialLocation: '/host/events',
  activeIndex: 1,
  child: HostEventsTabScreen(initialOrganizerId: _organizer.id, now: _now),
);
