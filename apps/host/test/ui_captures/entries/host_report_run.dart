// Marketing capture `host_report_run`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_reports.dart';

/// The report after a Sunday run.
final hostReportRunCapture = ScreenCaptureEntry(
  id: 'host_report_run',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.genericPhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.reportRun'],
  providerOverrides: marketingRunReport.overrides,
  builder: (context) => marketingRunReport.capture(),
);
