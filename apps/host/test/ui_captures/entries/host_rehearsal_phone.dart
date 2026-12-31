// Marketing capture `host_rehearsal_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_host_app/events/rehearsal_controller.dart';
import 'package:catch_host_app/events/rehearsal_screen.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/events/events_fixtures.dart' as events_fixtures;

const _session = 'marketing-rehearsal';

/// A practice run of Tuesday Trivia Night: check-in done, round one on.
final hostRehearsalPhoneCapture = ScreenCaptureEntry(
  id: 'host_rehearsal_phone',
  routeIds: const <String>['hostEventRehearsalScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostOperations.event.rehearsal'],
  disableAnimations: true,
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    hostRehearsalControllerProvider(
      _session,
    ).overrideWithValue(events_fixtures.rehearsalReady()),
  ],
  builder: (context) => const HostRehearsalScreen(
    organizerId: events_fixtures.eventsOrganizerId,
    sessionId: _session,
  ),
);
