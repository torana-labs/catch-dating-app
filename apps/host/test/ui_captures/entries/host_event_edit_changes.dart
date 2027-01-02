import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/edit/widgets/edit_event_review_sheet.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/event_membership_rules_fixture.dart';
import '../../support/events/events_fixtures.dart';
import '../shared/editor_step.dart';

final _event = tonightEvent.copyWith(
  meetingPoint: 'Harbour Room, main bar',
  meetingLocation: null,
  startingPointLat: 19.076,
  startingPointLng: 72.8777,
  description: 'Six rounds of trivia.',
);

final EventDraft _before = editDraftFromEvent(_event, savedAt: eventsNow);

final _edit = EventEdit(
  eventId: _event.id,
  organizerId: _event.organizerId,
  savedAt: eventsNow,
  before: _before,
  after: _before.copyWith(
    meetingPoint: 'Harbour Room, upstairs',
    locationDetails: 'Take the stairs beside the bar',
    description: 'Six rounds of trivia and a music round.',
  ),
);

/// An event whose plan has a stop with a place of its own.
final _planned = _event.copyWith(
  itinerary: const [
    EventItineraryItem(
      id: 'doors',
      kind: EventItineraryKind.gather,
      offsetMinutes: 0,
      durationMinutes: 15,
      title: 'Doors and team names',
    ),
    EventItineraryItem(
      id: 'break',
      kind: EventItineraryKind.breakTime,
      offsetMinutes: 60,
      durationMinutes: 15,
      title: 'Drinks on the terrace',
      description: 'Scores go up while everyone is outside.',
      location: EventMeetingLocation(
        name: 'Harbour Room terrace',
        latitude: 19.0761,
        longitude: 72.8778,
      ),
    ),
  ],
);

List<Object> _editorOverrides() => <Object>[
  watchEventPrivateAccessProvider(
    _event.id,
  ).overrideWithValue(const AsyncData(null)),
  eventWithoutMembershipRules(_event.id),
];

Widget _plannedEditor() => EditEventScreen(
  organizer: HostOperationsFixtures.primaryOrganizer,
  event: _planned,
  enableNetworkTiles: false,
  now: () => eventsNow,
);

/// Opens a plan step's sheet over the editor by pressing [key].
/// On a wide window the editor shows one of its steps at a time.
Future<void> _openPlanStep(WidgetTester tester, Finder target) async {
  await openEditorStep(tester, CreateStep.plan);
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

/// Changes to a published event that wait on this phone: the editor, the
/// review beside what guests see now, and the event's own page.
final hostEventEditChangeCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'edit_hosted_event_plan_step',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _editorOverrides(),
    builder: (_) => _plannedEditor(),
    drive: (tester) =>
        _openPlanStep(tester, find.text('Drinks on the terrace')),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_new_plan_step',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _editorOverrides(),
    builder: (_) => _plannedEditor(),
    drive: (tester) => _openPlanStep(
      tester,
      find.byKey(const ValueKey<String>('create-plan-add')),
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_changes',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _editorOverrides(),
    builder: (_) => EditEventScreen(
      organizer: HostOperationsFixtures.primaryOrganizer,
      event: _event,
      kept: _edit,
      enableNetworkTiles: false,
      now: () => eventsNow,
    ),
  ),
  ScreenCaptureEntry(
    id: 'edit_hosted_event_review',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => CatchRoot(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: EditEventReviewSheet(
          edit: _edit,
          currencyCode: 'INR',
          booked: 24,
          waiting: 3,
          onPublish: () {},
          onNotYet: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_changes_waiting',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => CatchRoot(
      child: CatchScreen(
        body: HostEventWorkspaceBody(
          state: workspaceReady(),
          now: eventsNow,
          unpublished: 3,
          onAction: (_) {},
          onRetry: () {},
        ),
      ),
    ),
  ),
];
