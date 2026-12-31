// Marketing capture `host_responses_committee`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/forms/forms_captures.dart';
import '../shared/marketing_format_forms.dart';

/// Everyone who applied to a society's core team.
final hostResponsesCommitteeCapture = ScreenCaptureEntry(
  id: 'host_responses_committee',
  routeIds: const <String>['hostFormBuilderScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.responsesCommittee',
  ],
  builder: (context) => hostResponsesCapture(
    title: marketingCommitteeForm,
    count: marketingCommitteeCount,
    entries: marketingCommitteeEntries,
  ),
);
