// Marketing capture `host_live_phone_quiz`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';

import '../../support/live/live_captures.dart';
import '../shared/host_live_capture.dart';

/// The live console on a phone in round two of a quiz.
final hostLivePhoneQuizCapture = ScreenCaptureEntry(
  id: 'host_live_phone_quiz',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: hostLivePhone,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.livePhoneQuiz'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostLiveCaptureOverrides(),
  ],
  builder: (context) =>
      AppRoleCapture(role: AppRole.host, child: hostLiveNowCapture()),
);
