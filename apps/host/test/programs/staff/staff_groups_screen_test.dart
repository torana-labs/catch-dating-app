import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_sheet.dart';
import 'package:catch_host_app/programs/staff/staff_event_screen.dart';
import 'package:catch_host_app/programs/staff/staff_groups_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assistance_accountability_repository.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_accountability_change.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_test_support/event_success/event_assistance_accountability_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _eventId = 'event-1';
final _now = DateTime.fromMillisecondsSinceEpoch(departureNow);

/// The board as the server answers it now.
class _Board extends Fake implements EventGroupDutyRepository {
  _Board(this.answer);
  EventGroupDuties Function() answer;
  var reads = 0;

  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) async {
    reads++;
    return answer();
  }
}

class _Visits extends Fake implements EventAssistanceAccountabilityRepository {
  final saved = <EventAssistanceAccountabilityChange>[];

  @override
  Future<EventAssistanceAccountabilityResult> apply(
    EventAssistanceAccountabilityChange change,
  ) async {
    saved.add(change);
    return accountabilityResult(
      accountabilityAppliedWire(change),
      scope: change.snapshot.scope,
    );
  }
}

HostOwnEventStaffGrant _grant({DateTime? dutiesUntil}) =>
    HostOwnEventStaffGrant(
      eventId: _eventId,
      organizerId: 'org-1',
      uid: groupDutyStaff,
      role: 'eventOperator',
      status: 'active',
      permissions: const {},
      expiresAt: _now.add(const Duration(hours: 5)),
      hasOperatorExpiry: true,
      operatorExpiresAt: null,
      groupDutiesExpireAt: dutiesUntil,
    );

Future<void> _pump(
  WidgetTester tester, {
  required _Board board,
  _Visits? visits,
  DateTime? dutiesUntil,
  Stream<String?>? account,
  Widget home = const StaffEventScreen(eventId: _eventId),
  bool loading = false,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => _now)),
        uidProvider.overrideWith(
          (ref) => account ?? Stream.value(groupDutyStaff),
        ),
        // The rules close every group, guest and payment document to staff.
        firebaseFirestoreProvider.overrideWith(
          (ref) => throw StateError('Group staff read no documents.'),
        ),
        hostEventOperatorAccessProvider(_eventId).overrideWith(
          (ref) async => throw const PermissionException('No door access.'),
        ),
        hostOwnEventStaffGrantProvider(
          eventId: _eventId,
          uid: groupDutyStaff,
        ).overrideWith(
          (ref) => Stream.value(
            _grant(
              dutiesUntil: dutiesUntil ?? _now.add(const Duration(hours: 1)),
            ),
          ),
        ),
        eventGroupDutyRepositoryProvider.overrideWithValue(board),
        eventAssistanceAccountabilityRepositoryProvider.overrideWithValue(
          visits ?? _Visits(),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  // A loading indicator never stops moving.
  await (loading
      ? pumpFeatureUiFor(tester, const Duration(milliseconds: 200))
      : pumpFeatureUi(tester));
}

void main() {
  testWidgets('a group lead sees only their group and its records', (
    tester,
  ) async {
    await _pump(
      tester,
      board: _Board(
        () => groupDuties(groups: [groupDutyWire(withCheckpoint: true)]),
      ),
    );

    expect(find.byType(StaffGroupsScreen), findsOneWidget);
    expect(find.byType(DoorScreen), findsNothing);
    expect(find.text('Lakeside run'), findsOneWidget);
    expect(find.text('Steady pace'), findsOneWidget);
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.text('We’ve left'), findsOneWidget);
    expect(find.text('Who reached this stop'), findsOneWidget);
    expect(find.byKey(const ValueKey('staff-groups-door')), findsNothing);

    await tester.tap(find.text('We’ve left'));
    await pumpFeatureUi(tester);
    expect(find.byType(EventAssistanceDepartureSheet), findsOneWidget);
    expect(find.byKey(const ValueKey('departure.destination')), findsOneWidget);
    expect(find.textContaining('Departure is unavailable'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a sweep is never offered a departure', (tester) async {
    await _pump(
      tester,
      board: _Board(
        () => groupDuties(
          groups: [
            groupDutyWire(
              duty: AssistanceGroupDuty.sweep,
              withCheckpoint: true,
            ),
          ],
        ),
      ),
    );

    expect(find.text('We’ve left'), findsNothing);
    await tester.tap(find.text('Who reached this stop'));
    await pumpFeatureUi(tester);
    expect(find.byType(EventAssistanceCheckpointSheet), findsOneWidget);
    // Changing who reports stays with the host.
    expect(
      find.byKey(const ValueKey('checkpoint.manageRequest')),
      findsNothing,
    );
  });

  testWidgets('recording a visit reads the groups again', (tester) async {
    var disposition = 'unresolved';
    final board = _Board(
      () => groupDuties(groups: [groupDutyWire(disposition: disposition)]),
    );
    final visits = _Visits();
    await _pump(tester, board: board, visits: visits);
    expect(board.reads, 1);

    await tester.tap(find.text('Asha Menon'));
    await pumpFeatureUi(tester);
    expect(find.byType(EventAssistanceVisitSheet), findsOneWidget);
    expect(board.reads, 1, reason: 'the sheet shares the screen’s read');

    disposition = 'returned';
    await tester.tap(find.text('They’re back'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('visit.save')));
    await pumpFeatureUi(tester);
    expect(visits.saved.single.snapshot.scope.group, groupDutyScope());
    expect(board.reads, 2);
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    expect(find.text('Back'), findsOneWidget);
    expect(board.reads, 2, reason: 'nothing polls');
  });

  testWidgets('a duty the server ended shows an error, not the last groups', (
    tester,
  ) async {
    await _pump(
      tester,
      board: _Board(
        () => throw const PermissionException('No live group duty.'),
      ),
    );

    expect(find.text('Steady pace'), findsNothing);
    expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
  });

  testWidgets('an expired duty never asks for the groups', (tester) async {
    final board = _Board(groupDuties);
    await _pump(
      tester,
      board: board,
      dutiesUntil: _now.subtract(const Duration(minutes: 1)),
    );

    expect(find.byType(StaffGroupsScreen), findsNothing);
    expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
    expect(board.reads, 0);
  });

  testWidgets('a slow sign-in is not shown as a refusal', (tester) async {
    final account = StreamController<String?>();
    addTearDown(account.close);
    await _pump(
      tester,
      board: _Board(groupDuties),
      account: account.stream,
      loading: true,
    );
    expect(find.byType(CatchLocalizedErrorState), findsNothing);

    account.add(groupDutyStaff);
    await pumpFeatureUi(tester);
    expect(find.byType(StaffGroupsScreen), findsOneWidget);
  });

  testWidgets('a failed sign-in shows an error, not endless loading', (
    tester,
  ) async {
    final board = _Board(groupDuties);
    await _pump(
      tester,
      board: board,
      account: Stream.error(
        const NetworkException('offline', 'No connection.'),
      ),
      home: const StaffGroupsScreen(
        organizerId: 'org-1',
        eventId: _eventId,
        hasDoor: false,
      ),
    );
    expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
    expect(board.reads, 0);
  });
}
