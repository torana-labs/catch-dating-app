// Marketing capture `host_mix_teams`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../shared/host_live_capture.dart';
import '../shared/marketing_format_boards.dart';

/// A team social about to mix its groups.
final hostMixTeamsCapture = ScreenCaptureEntry(
  id: 'host_mix_teams',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.mixTeams'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...marketingTeamMixOverrides(),
  ],
  builder: (context) =>
      AppRoleCapture(role: AppRole.host, child: marketingTeamMixCapture()),
);
