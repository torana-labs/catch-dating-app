// Marketing capture `host_door_workshop`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_doors.dart';

/// The door of a full pottery workshop.
final hostDoorWorkshopCapture = ScreenCaptureEntry(
  id: 'host_door_workshop',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.doorWorkshop'],
  providerOverrides: marketingWorkshopDoor.overrides,
  builder: (context) => marketingWorkshopDoor.capture(),
);
