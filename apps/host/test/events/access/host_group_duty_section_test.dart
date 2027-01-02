import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/events/access/host_group_duty_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Staff extends Fake implements EventAssistanceGroupStaffRepository {
  _Staff([this.duties = const []]);
  final List<EventGroupStaffDuty> duties;
  Object? failure;

  /// Holds a save until the test lets it go.
  Completer<void>? gate;
  final saved =
      <
        ({
          EventAssistanceGroupScope scope,
          EventGroupStaffPerson person,
          AssistanceGroupStaffDecision decision,
        })
      >[];

  @override
  Stream<List<EventGroupStaffDuty>> watch({
    required String organizerId,
    required String eventId,
  }) => Stream.value(duties);

  @override
  Future<void> save({
    required EventAssistanceGroupScope scope,
    required EventGroupStaffPerson person,
    required AssistanceGroupStaffDecision decision,
    required String requestId,
  }) async {
    if (failure case final failure?) throw failure;
    saved.add((scope: scope, person: person, decision: decision));
    await gate?.future;
  }
}

Event _run() => buildEvent(
  eventFormat: EventFormatSnapshot.fromActivityKind(
    ActivityKind.socialRun,
    activityDetails: {
      'routePlan': RouteEventPlan.socialRun
          .copyWith(
            paceGroups: const [
              RoutePaceGroup(
                id: 'steady',
                label: 'Steady pace',
                sortOrder: 0,
                targetPaceSecondsPerKm: 390,
              ),
              RoutePaceGroup(
                id: 'easy',
                label: 'Easy pace',
                sortOrder: 1,
                targetPaceSecondsPerKm: 450,
              ),
            ],
          )
          .toJson(),
    },
  ),
);

Future<void> _pump(
  WidgetTester tester,
  _Staff staff, {
  Event? event,
  Duration beforeEnd = const Duration(hours: 2),
  Object? eventFailure,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final shown = event ?? _run();
  await pumpEventsTestApp(
    tester,
    Scaffold(
      body: SingleChildScrollView(
        child: HostGroupDutySection(
          organizerId: shown.organizerId,
          eventId: shown.id,
        ),
      ),
    ),
    overrides: [
      appClockProvider.overrideWithValue(
        AppClock.custom(() => shown.endTime.subtract(beforeEnd)),
      ),
      watchEventProvider(shown.id).overrideWith(
        (ref) => eventFailure == null
            ? Stream.value(shown)
            : Stream.error(eventFailure),
      ),
      eventAssistanceGroupStaffRepositoryProvider.overrideWithValue(staff),
    ],
    signedInUid: 'host-1',
  );
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('adds someone by phone until an hour after the event', (
    tester,
  ) async {
    final staff = _Staff();
    final event = _run();
    await _pump(tester, staff, event: event);

    await tester.tap(find.byKey(const ValueKey('group-duty.add')));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Save'));
    await pumpFeatureUi(tester);
    expect(staff.saved, isEmpty, reason: 'a phone number is needed');

    await tester.enterText(find.byType(EditableText), '+91 90000 00000');
    await tester.tap(find.text('Save'));
    await pumpFeatureUi(tester);

    final save = staff.saved.single;
    expect(save.scope.groupId, 'steady');
    expect(
      (save.person as EventGroupStaffByPhone).phoneNumber,
      '+919000000000',
    );
    final decision = save.decision as AssistanceAssignGroupDuty;
    expect(decision.duty, AssistanceGroupDuty.lead);
    expect(
      decision.expiresAt,
      event.endTime.add(const Duration(hours: 1)).millisecondsSinceEpoch,
    );
  });

  testWidgets('removes a known person after a confirmation', (tester) async {
    final event = _run();
    final staff = _Staff([
      EventGroupStaffDuty(
        uid: 'staff-1',
        displayName: 'Asha Menon',
        groupId: 'easy',
        duty: AssistanceGroupDuty.pacer,
        expiresAt: event.endTime.millisecondsSinceEpoch,
      ),
    ]);
    await _pump(tester, staff, event: event);
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.textContaining('Easy pace · Pacer'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await pumpFeatureUi(tester);
    expect(staff.saved, isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.widgetWithText(CatchButton, 'Remove'),
      ),
    );
    await pumpFeatureUi(tester);

    expect((staff.saved.single.person as EventGroupStaffKnown).uid, 'staff-1');
    expect(staff.saved.single.decision, isA<AssistanceRemoveGroupDuty>());
  });

  testWidgets('two duties removed one after the other are both removed', (
    tester,
  ) async {
    final event = _run();
    final staff = _Staff([
      for (final (uid, name) in [('staff-1', 'Asha'), ('staff-2', 'Dev')])
        EventGroupStaffDuty(
          uid: uid,
          displayName: name,
          groupId: 'easy',
          duty: AssistanceGroupDuty.pacer,
          expiresAt: event.endTime.millisecondsSinceEpoch,
        ),
    ])..gate = Completer<void>();
    await _pump(tester, staff, event: event);
    for (final uid in ['staff-1', 'staff-2']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('group-duty.$uid.easy')),
          matching: find.text('Remove'),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(CatchButton, 'Remove'),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    }
    expect(staff.saved, hasLength(1), reason: 'the second waits its turn');
    staff.gate!.complete();
    await pumpFeatureUi(tester);
    expect(
      [
        for (final save in staff.saved)
          (save.person as EventGroupStaffKnown).uid,
      ],
      ['staff-1', 'staff-2'],
    );
  });

  testWidgets('shows a refused save', (tester) async {
    final staff = _Staff()
      ..failure = const PermissionException('Not a manager.');
    await _pump(tester, staff);
    await tester.tap(find.byKey(const ValueKey('group-duty.add')));
    await pumpFeatureUi(tester);
    await tester.enterText(find.byType(EditableText), '+91 90000 00000');
    await tester.tap(find.text('Save'));
    await pumpFeatureUi(tester);
    expect(find.text('You don’t have permission to do that.'), findsOneWidget);
  });

  testWidgets('waits until a duty can last to the end of the event', (
    tester,
  ) async {
    await _pump(tester, _Staff(), beforeEnd: const Duration(days: 30));
    expect(find.byKey(const ValueKey('group-duty.add')), findsNothing);
    expect(find.textContaining('You can add group staff from'), findsOneWidget);
  });

  testWidgets('an event that stays in one place has no group staff', (
    tester,
  ) async {
    await _pump(
      tester,
      _Staff(),
      event: buildEvent(
        eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.pubQuiz),
      ),
    );
    expect(find.text('Group staff'), findsNothing);
  });

  testWidgets('says so when the event did not load', (tester) async {
    await _pump(
      tester,
      _Staff(),
      eventFailure: const NetworkException('offline', 'No connection.'),
    );
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    expect(find.text('Group staff'), findsNothing);
  });
}
