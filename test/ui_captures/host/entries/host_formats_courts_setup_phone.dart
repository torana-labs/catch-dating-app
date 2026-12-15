// Marketing capture `host_formats_courts_setup_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/hosts/live/formats_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import '../shared/host_live_capture.dart';

final hostFormatsCourtsSetupPhoneCapture = ScreenCaptureEntry(
  id: 'host_formats_courts_setup_phone',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.formatsCourtsSetup',
  ],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostFormatsCaptureOverrides(),
  ],
  builder: (context) => AppRoleCapture(
    role: AppRole.host,
    child: hostFormatsCourtsSetupCapture(),
  ),
);
