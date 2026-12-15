// Marketing capture `host_create_runs`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import '../shared/marketing_vertical_drafts.dart';

/// Creating a Sunday social run in Catch Host: the first step of the create flow.
final hostCreateRunsCapture = ScreenCaptureEntry(
  id: 'host_create_runs',
  routeIds: const <String>['hostCreateEventScreen'],
  device: CaptureDevice.genericPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.createRunClubs',
  ],
  disableAnimations: true,
  providerOverrides: marketingVerticalCreateOverrides(),
  builder: (context) => marketingVerticalCreateCapture('run-clubs'),
);
