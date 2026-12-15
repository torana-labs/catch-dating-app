// Marketing capture `host_people_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/people/people_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostPeoplePhoneCapture = ScreenCaptureEntry(
  id: 'host_people_phone',
  routeIds: const <String>['hostAudienceScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.people.list'],
  providerOverrides: hostPeopleCaptureOverrides(),
  builder: (context) => hostPeopleCapture(),
);
