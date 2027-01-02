// Marketing capture `host_report_supper`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_format_reports.dart';

/// The report after a long-table supper.
final hostReportSupperCapture = ScreenCaptureEntry(
  id: 'host_report_supper',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.genericPhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.reportSupper'],
  providerOverrides: marketingSupperReport.overrides,
  builder: (context) => marketingSupperReport.capture(),
);
