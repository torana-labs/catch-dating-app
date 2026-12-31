// Marketing capture `host_seating_supper`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../shared/host_live_capture.dart';
import '../shared/marketing_supper_seating.dart';

/// The Room view on a phone: twelve supper guests at two tables.
final hostSeatingSupperCapture = ScreenCaptureEntry(
  id: 'host_seating_supper',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.seatingSupper'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...marketingSupperSeatingOverrides(),
  ],
  builder: (context) => AppRoleCapture(
    role: AppRole.host,
    child: marketingSupperSeatingCapture(),
  ),
);
