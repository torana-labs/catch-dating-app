import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_host_app/create/edit/widgets/edit_event_review_sheet.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/events/event_membership_rules_fixture.dart';
import '../../support/events/events_fixtures.dart';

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

/// Changes to a published event that wait on this phone: the editor, the
/// review beside what guests see now, and the event's own page.
final hostEventEditChangeCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'edit_hosted_event_changes',
    routeIds: const <String>['hostAppEditEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      watchEventPrivateAccessProvider(
        _event.id,
      ).overrideWithValue(const AsyncData(null)),
      eventWithoutMembershipRules(_event.id),
    ],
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
