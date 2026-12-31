// Marketing capture `host_groups_back_run`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../../support/live/formats_captures.dart';
import '../shared/host_live_capture.dart';

/// A run on the way back: each pod counted, three runners still out.
final hostGroupsBackRunCapture = ScreenCaptureEntry(
  id: 'host_groups_back_run',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.groupsBackRun'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostFormatsCaptureOverrides(),
  ],
  builder: (context) =>
      AppRoleCapture(role: AppRole.host, child: hostFormatsRunCapture()),
);
