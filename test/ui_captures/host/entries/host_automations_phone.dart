// Marketing capture `host_automations_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/people/people_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostAutomationsPhoneCapture = ScreenCaptureEntry(
  id: 'host_automations_phone',
  routeIds: const <String>['hostAudienceAutomationsScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.automations'],
  providerOverrides: hostPeopleCaptureOverrides(),
  builder: (context) => hostAutomationsCapture(),
);
