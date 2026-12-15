// Marketing capture `host_responses_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/forms/forms_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostResponsesPhoneCapture = ScreenCaptureEntry(
  id: 'host_responses_phone',
  routeIds: const <String>['hostFormBuilderScreen', 'hostFormAnalyticsScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.forms.responses'],
  builder: (_) => hostFormsCaptures['host_responses_phone']!(),
);
