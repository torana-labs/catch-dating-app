// Marketing capture `host_offsite_arrivals`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_offsite_staff.dart';

/// A company offsite landing: which team is at the curb and who is next.
final hostOffsiteArrivalsCapture = ScreenCaptureEntry(
  id: 'host_offsite_arrivals',
  routeIds: const <String>['hostWorkArrivalsScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.offsiteArrivals',
  ],
  providerOverrides: marketingOffsiteOverrides(),
  builder: (context) => marketingOffsiteArrivalsCapture(),
);
