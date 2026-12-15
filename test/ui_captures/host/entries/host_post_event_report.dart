// Marketing capture `host_post_event_report`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_dating_app/hosts/insights/host_event_report_screen.dart';
import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_organizer.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_report_event.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../catalog/shared/marketing_host_live.dart';
import '../../catalog/shared/marketing_host_report_data.dart';

final hostPostEventReportCapture = ScreenCaptureEntry(
  id: 'host_post_event_report',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.iphone17Pro,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.postEventReport',
  ],
  providerOverrides: [
    ...marketingHostManageOverrides(
      marketingHostReportEvent,
      complete: true,
      reviews: marketingHostReportReviews,
    ),
    ...marketingHostReportOverrides(marketingHostReportEvent),
  ],
  builder: (context) => HostEventReportScreen(
    organizer: marketingHostOrganizer,
    event: marketingHostReportEvent,
    now: hostMarketingIndiaScenario.clock('followUp'),
  ),
);
