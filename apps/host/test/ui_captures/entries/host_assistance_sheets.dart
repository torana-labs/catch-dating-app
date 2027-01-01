// What a host opens on a guest or a group while an event runs, and the same
// sheets in a practice run, each with the server's own made-up samples.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_checkpoint_request_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_checkpoint_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_departure_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_membership_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_visit_sheet.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_accountability_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_membership_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_movement_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_settings_ui_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_delivery_queue_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_help_queue_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_runtime_ui_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../live/assistance/event_assistance_checkpoint_request_widget_fixtures.dart';
import '../../live/assistance/event_assistance_delivery_widget_fixtures.dart';
import '../../live/assistance/event_assistance_help_widget_fixtures.dart';

final _signedIn = uidProvider.overrideWith((ref) => Stream.value('host-1'));

List<Override> _practice(EventRehearsalRepository Function() repository) => [
  _signedIn,
  eventRehearsalRepositoryProvider.overrideWith((ref) => repository()),
];

List<Override> _help() => [
  _signedIn,
  eventAssistanceCasesRepositoryProvider.overrideWith((ref) => HelpUiLive()),
];

List<Override> _delivery() => [
  _signedIn,
  eventAssistanceDeliveriesRepositoryProvider.overrideWith(
    (ref) => DeliveryUiLive(),
  ),
];

/// A practice run read once, whose saves never get an answer.
class _Unanswered extends HelpUiPractice {
  _Unanswered.visit() {
    snapshot = practiceVisitSnapshot();
  }

  _Unanswered.group() {
    snapshot = practiceMembershipSnapshot();
  }

  void loseAnswer() => writes.last.result.completeError(
    const NetworkException('unavailable', 'Offline'),
  );
}

Future<void> _press(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

/// A practice group that is about to leave.
class _MovingRun extends Fake implements EventRehearsalRepository {
  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => _moving;

  @override
  Future<RehearsalMovementReview> fetchMovement({
    required EventRehearsalBootstrap snapshot,
    required RehearsalMovementSelection selection,
    required String actorUid,
  }) async => _moving.movementReview!;
}

final _moving = movementSnapshot();

Future<void> _change(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Change'));
  await tester.pump();
  await tester.tap(find.text('Change'));
  await pumpFeatureUi(tester);
}

/// The stop the first practice trip went to.
final _stop = RehearsalMovementSelection(
  scope: CheckpointRequestUiPractice().snapshot.movementReview!.selection.scope,
  progressRevision: 1,
);

final _visitRun = _Unanswered.visit();

final hostAssistanceSheetCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_assistance_visit_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(_Unanswered.visit),
    builder: (_) => EventRehearsalVisitSheet(
      scope: practiceVisitSnapshot().accountabilityReviews!.rows.first.scope,
      guestName: 'Asha Menon',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_visit_sheet_unconfirmed',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(() => _visitRun),
    drive: (tester) async {
      await _press(tester, 'visit.resolve.returned');
      await _press(tester, 'visit.save');
      _visitRun.loseAnswer();
      await tester.pump();
      await tester.pump();
    },
    builder: (_) => EventRehearsalVisitSheet(
      scope: practiceVisitSnapshot().accountabilityReviews!.rows.first.scope,
      guestName: 'Asha Menon',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_group_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(_Unanswered.group),
    drive: (tester) => _press(tester, 'membership.choose.place'),
    builder: (_) => EventRehearsalMembershipSheet(
      scope: practiceMembershipSnapshot().membershipReviews!.rows.first.scope,
      guestName: 'Asha Menon',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_help_queue_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _help(),
    builder: (_) => EventAssistanceHelpQueueSheet(
      organizerId: helpQueueQuery().organizerId,
      eventId: helpQueueQuery().eventId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_help_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _help(),
    drive: (tester) => _press(tester, 'help.choose.transfer'),
    builder: (_) => EventAssistanceHelpSheet(
      scope: helpQueuePage('initial').cases.single.scope,
      query: helpQueueQuery(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_delivery_queue_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _delivery(),
    builder: (_) => EventAssistanceDeliveryQueueSheet(
      organizerId: deliveryQueueQuery().organizerId,
      eventId: deliveryQueueQuery().eventId,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_delivery_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _delivery(),
    builder: (_) => EventAssistanceDeliverySheet(
      scope: deliveryQueuePageFor(
        deliveryQueueFixture('uncertain'),
        deliveryQueueQuery(),
      ).deliveries.firstWhere((row) => row.status.name == 'unknown').scope,
      query: deliveryQueueQuery(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_checkpoint_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(CheckpointRequestUiPractice.new),
    builder: (_) => EventRehearsalCheckpointSheet(selection: _stop),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_checkpoint_request_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(CheckpointRequestUiPractice.new),
    builder: (_) => EventRehearsalCheckpointRequestSheet(selection: _stop),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_checkpoint_reassign_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(CheckpointRequestUiPractice.new),
    drive: (tester) => _press(tester, 'checkpoint.request.changeReporter'),
    builder: (_) => EventRehearsalCheckpointRequestSheet(selection: _stop),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_departure_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(_MovingRun.new),
    drive: (tester) async {
      await _press(tester, 'departure.destination');
      final stop = _moving.movementReview!.destinations
          .firstWhere((d) => d.target is! AssistanceFixedPlace)
          .label;
      await tester.tap(find.text(stop).hitTestable());
      await pumpFeatureUi(tester);
      await _press(tester, 'departure.recordRoster');
    },
    builder: (_) => EventRehearsalDepartureSheet(
      selection: _moving.movementReview!.selection,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_late_guests_sheet',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(
      () => SettingsUiRepository(stage: 'configured'),
    ),
    builder: (_) => EventRehearsalSettingsSheet(
      sessionId: SettingsUiRepository().snapshot.session.id,
      groupId: 'event:whole',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_late_guests_sheet_changing',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(
      () => SettingsUiRepository(stage: 'configured'),
    ),
    drive: _change,
    builder: (_) => EventRehearsalSettingsSheet(
      sessionId: SettingsUiRepository().snapshot.session.id,
      groupId: 'event:whole',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_messages_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      _signedIn,
      eventAssistanceRuntimeRepositoryProvider.overrideWith(
        (ref) => RuntimeUiRepository(stage: 'configured'),
      ),
    ],
    builder: (_) =>
        EventAssistanceRuntimeSheet(scope: RuntimeUiRepository().view.scope),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_practice_messages_sheet_changing',
    routeIds: const <String>['hostEventRehearsalPracticeToolsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _practice(
      () => SettingsUiRepository(stage: 'configured'),
    ),
    drive: _change,
    builder: (_) => EventRehearsalSettingsSheet(
      sessionId: SettingsUiRepository().snapshot.session.id,
    ),
  ),
];
