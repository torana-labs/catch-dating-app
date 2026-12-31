// Marketing capture `host_rules_supper`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../shared/host_live_capture.dart';
import '../shared/marketing_format_boards.dart';

/// The booking answers that shape a supper's tables.
final hostRulesSupperCapture = ScreenCaptureEntry(
  id: 'host_rules_supper',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.rulesSupper'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...marketingRulesOverrides(),
  ],
  builder: (context) => AppRoleCapture(
    role: AppRole.host,
    child: marketingRulesCapture(marketingSupperRulesEvent),
  ),
);
