// Marketing capture `host_programme_inbox_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/programmes/planner_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostProgrammeInboxPhoneCapture = ScreenCaptureEntry(
  id: 'host_programme_inbox_phone',
  routeIds: const <String>['hostProgramWorkspaceScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['weddingsPilot.planner.inbox'],
  providerOverrides: plannerCaptureOverrides(),
  builder: (context) => plannerInboxListCapture(),
);
