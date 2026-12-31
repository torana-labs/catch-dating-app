// Marketing capture `host_door_run`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_doors.dart';

/// The door of a Sunday run, everyone checked in so far.
final hostDoorRunCapture = ScreenCaptureEntry(
  id: 'host_door_run',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.doorRun'],
  providerOverrides: marketingRunDoor.overrides,
  builder: (context) => marketingRunDoor.capture(),
);
