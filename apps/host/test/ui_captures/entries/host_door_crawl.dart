// Marketing capture `host_door_crawl`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_doors.dart';

/// The door of the first bar of a pub crawl.
final hostDoorCrawlCapture = ScreenCaptureEntry(
  id: 'host_door_crawl',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.doorCrawl'],
  providerOverrides: marketingCrawlDoor.overrides,
  builder: (context) => marketingCrawlDoor.capture(),
);
