// Marketing capture `host_crawl_sweep`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../../support/live/formats_captures.dart';
import '../shared/host_live_capture.dart';

/// A pub crawl's end-of-night sweep: who is home and who is not.
final hostCrawlSweepCapture = ScreenCaptureEntry(
  id: 'host_crawl_sweep',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.crawlSweep'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostFormatsCaptureOverrides(),
  ],
  builder: (context) =>
      AppRoleCapture(role: AppRole.host, child: hostFormatsCrawlSweepCapture()),
);
