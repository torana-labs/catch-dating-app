// Marketing capture `host_staff_door_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/programmes/staff_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostStaffDoorPhoneCapture = ScreenCaptureEntry(
  id: 'host_staff_door_phone',
  routeIds: const <String>['hostWorkDoorScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['weddingsPilot.staff.door'],
  providerOverrides: hostStaffCaptureOverrides(
    outbox: staffOfflineOutbox(),
    offline: true,
  ),
  builder: (context) => hostStaffDoorCapture(),
);
