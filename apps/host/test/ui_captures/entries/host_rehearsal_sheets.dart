// The rehearsal's practice tools with a practice team, its three practice
// steps, and the sheets a host opens from them, each on made-up guests.

import 'dart:convert';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/rehearsal_late_join_sheet.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_setup_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_customise_sheet.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_movement_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_source_event_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_steps_fixtures.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/rehearsal_late_join_fixtures.dart';

final _signedIn = uidProvider.overrideWith((ref) => Stream.value('host-1'));

/// A rehearsal read as it is, where nothing is saved.
class _Practice extends Fake implements EventRehearsalRepository {
  _Practice(this.rehearsal);

  final EventRehearsalBootstrap rehearsal;

  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => rehearsal;

  @override
  Future<RehearsalMovementReview> fetchMovement({
    required EventRehearsalBootstrap snapshot,
    required RehearsalMovementSelection selection,
    required String actorUid,
  }) async => RehearsalMovementReview.fromJson(
    movementSample('departed')['review'],
    session: snapshot.session,
    actors: snapshot.actors,
    selection: selection,
    expectedActorUid: actorUid,
  );
}

final _team = EventRehearsalBootstrap.fromCallableData(
  (jsonDecode(
        repoFile(
          'packages/catch_test_support/lib/event_rehearsal/fixtures/staff_reviews.json',
        ).readAsStringSync(),
      )
      as Map)['manager'],
);

List<Override> _run(EventRehearsalBootstrap rehearsal) => [
  _signedIn,
  eventRehearsalRepositoryProvider.overrideWith((ref) => _Practice(rehearsal)),
  eventRehearsalProvider(
    rehearsal.session.id,
  ).overrideWith((ref) => Stream.value(rehearsal)),
];

final hostRehearsalSheetCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_rehearsal_tools_with_team',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _run(_team),
    builder: (_) => HostRehearsalPracticeToolsScreen(
      organizerId: _team.session.organizerId,
      sessionId: _team.session.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_team_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _run(_team),
    drive: (tester) async {
      final add = find.byKey(const ValueKey('practice.staff.add'));
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await pumpFeatureUi(tester);
    },
    cleanup: (tester) async {
      Navigator.of(tester.element(find.byType(CatchSheet))).pop();
      await pumpFeatureUi(tester);
    },
    builder: (_) => HostRehearsalPracticeToolsScreen(
      organizerId: _team.session.organizerId,
      sessionId: _team.session.id,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_practice_steps',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _run(practiceStepsRehearsal()),
    drive: (tester) async {
      await tester.tap(find.byKey(const ValueKey('rehearsal-move-actor-01')));
      await pumpFeatureUi(tester);
    },
    builder: (_) => CatchScreen(
      body: CatchPageBody.sections([
        EventRehearsalStepsSection(rehearsal: practiceStepsRehearsal()),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_setup_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [_signedIn],
    builder: (_) => EventRehearsalSetupSheet(
      session: _team.session,
      onSave: (_, _, _, _) async => true,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_customise_sheet',
    routeIds: const <String>['hostEventRehearsalStartScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => EventRehearsalCustomiseSheet(
      configuration: EventRehearsalConfiguration.defaults(
        organizerDefaults: const OrganizerHostDefaults(),
        event: rehearsalSourceEvent(),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_late_guest_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _run(lateJoinSnapshot('departed')),
    builder: (_) => const HostRehearsalLateJoinSheet(
      sessionId: 'session-1',
      actorId: 'actor-01',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_rehearsal_late_guest_sheet_automatic',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _run(lateJoinAutomaticSnapshot('departed')),
    builder: (_) => const HostRehearsalLateJoinSheet(
      sessionId: 'session-1',
      actorId: 'actor-01',
    ),
  ),
];
