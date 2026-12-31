// Marketing capture `host_events_community`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_community_events.dart';

/// A book club's coming meetups, with the places filled on each.
final hostEventsCommunityCapture = ScreenCaptureEntry(
  id: 'host_events_community',
  routeIds: const <String>['hostEventsScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.eventsCommunity',
  ],
  providerOverrides: marketingCommunityEventsOverrides(),
  builder: (context) => marketingCommunityEventsCapture(),
);
