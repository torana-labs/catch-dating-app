// Marketing capture `host_groups_back_trek`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../shared/host_live_capture.dart';
import '../shared/marketing_format_boards.dart';

/// A trek on the way down: two groups back, two people still out.
final hostGroupsBackTrekCapture = ScreenCaptureEntry(
  id: 'host_groups_back_trek',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.groupsBackTrek',
  ],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...marketingTrekBackOverrides(),
  ],
  builder: (context) =>
      AppRoleCapture(role: AppRole.host, child: marketingTrekBackCapture()),
);
