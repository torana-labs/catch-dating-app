import 'dart:async';

import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

import '../ui_captures/shared/door_capture.dart';

/// Attendance as the server would take it: each change comes back through
/// the attendee stream, unless the test makes it fail.
class _Roster extends Fake implements HostOperationalRosterController {
  _Roster(this.attendees);

  final StreamController<List<EventAttendee>> attendees;
  final calls = <(String, bool)>[];
  Object? failure;
  Object? flushFailure;

  @override
  Future<HostAttendanceOutboxSummary> setAttendance({
    required String eventId,
    required EventAttendee attendee,
    required String clientOperationId,
  }) async {
    calls.add((attendee.id, !attendee.isCheckedIn));
    if (failure case final failure?) throw failure;
    return const HostAttendanceOutboxSummary([]);
  }

  @override
  Future<HostAttendanceOutboxSummary> loadAttendanceOutbox(
    String eventId,
  ) async => const HostAttendanceOutboxSummary([]);

  @override
  Future<HostAttendanceOutboxSummary> flushAttendanceOutbox(
    String eventId,
  ) async {
    if (flushFailure case final failure?) throw failure;
    return const HostAttendanceOutboxSummary([]);
  }
}

List<EventAttendee> _guests({required bool devIn}) => [
  doorAttendee(
    'dp',
    'Dev Patel',
    status: devIn
        ? EventAttendeeStatus.checkedIn
        : EventAttendeeStatus.registered,
    checkedInAt: devIn ? doorNow : null,
  ),
  doorAttendee('rk', 'Rhea Kapoor'),
];

typedef _Door = ({
  _Roster roster,
  StreamController<List<EventAttendee>> attendees,
  StreamController<List<ConnectivityResult>> connection,
});

Future<_Door> _pump(WidgetTester tester, {required bool devIn}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final attendees = StreamController<List<EventAttendee>>.broadcast();
  final connection = StreamController<List<ConnectivityResult>>.broadcast();
  addTearDown(attendees.close);
  addTearDown(connection.close);
  final roster = _Roster(attendees);
  final guests = watchEventAttendeesProvider(doorEvent.id);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        // The door's own fixtures, with the connection and the guests here.
        for (final (index, value) in doorCaptureOverrides().indexed)
          if (index != 1 && index != 2 && index != 4) value,
        appConnectivityProvider.overrideWith((ref) => connection.stream),
        guests.overrideWith((ref) => attendees.stream),
        hostOperationalRosterControllerProvider.overrideWithValue(roster),
      ].cast<Override>(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: DoorScreen(eventId: doorEvent.id, initialEvent: doorEvent),
      ),
    ),
  );
  await tester.pump();
  attendees.add(_guests(devIn: devIn));
  await pumpFeatureUi(tester);
  return (roster: roster, attendees: attendees, connection: connection);
}

Future<void> _openDev(WidgetTester tester) async {
  await tester.tap(find.text('In').first);
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Dev Patel'));
  await pumpFeatureUi(tester);
}

final _undo = find.byKey(const ValueKey<String>('door-guest-undo'));
final _failure = find.byKey(const ValueKey<String>('door-failure'));

void main() {
  testWidgets('a guest who is in is undone from their sheet', (tester) async {
    final door = await _pump(tester, devIn: true);
    await _openDev(tester);
    await tester.tap(_undo);
    await pumpFeatureUi(tester);
    expect(door.roster.calls, [('design-door-dp', false)]);
  });

  testWidgets('Undo never checks in someone a colleague already undid', (
    tester,
  ) async {
    final door = await _pump(tester, devIn: true);
    await _openDev(tester);
    door.attendees.add(_guests(devIn: false));
    await pumpFeatureUi(tester);
    await tester.tap(_undo);
    await pumpFeatureUi(tester);
    expect(door.roster.calls, isEmpty);
  });

  testWidgets('a failed check-in stays said while the phone reconnects', (
    tester,
  ) async {
    final door = await _pump(tester, devIn: false);
    door.roster
      ..failure = StateError('refused')
      ..flushFailure = StateError('still offline');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('door-guest-design-door-dp')),
        matching: find.text('Check in'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(_failure, findsOneWidget);
    final said = tester.widget(_failure);

    door.connection.add(const [ConnectivityResult.wifi]);
    await pumpFeatureUi(tester);
    expect(tester.widget(_failure), same(said));

    // The next thing the host does clears it.
    door.roster.failure = null;
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('door-guest-design-door-rk')),
        matching: find.text('Check in'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(_failure, findsNothing);
  });
}
