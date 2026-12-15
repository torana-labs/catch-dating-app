// Marketing capture `host_person_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/people/people_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostPersonPhoneCapture = ScreenCaptureEntry(
  id: 'host_person_phone',
  routeIds: const <String>['hostCustomerDetailScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.person'],
  providerOverrides: hostPeopleCaptureOverrides(),
  builder: (context) => hostPersonCapture(),
);
