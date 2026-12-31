// Marketing capture `host_door_supper`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_doors.dart';

/// The door of a long-table supper.
final hostDoorSupperCapture = ScreenCaptureEntry(
  id: 'host_door_supper',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.doorSupper'],
  providerOverrides: marketingSupperDoor.overrides,
  builder: (context) => marketingSupperDoor.capture(),
);
