// Marketing capture `host_response_committee`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/forms/forms_captures.dart';
import '../shared/marketing_format_forms.dart';

/// One person's answers for a society's core team.
final hostResponseCommitteeCapture = ScreenCaptureEntry(
  id: 'host_response_committee',
  routeIds: const <String>['hostFormResponseDetailScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.responseCommittee',
  ],
  builder: (context) => hostResponseCapture(marketingCommitteeResponse),
);
