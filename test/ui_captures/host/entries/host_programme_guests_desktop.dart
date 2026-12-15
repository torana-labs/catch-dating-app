// Marketing capture `host_programme_guests_desktop`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/hosts/programmes/planner_captures.dart';

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

final hostProgrammeGuestsDesktopCapture = ScreenCaptureEntry(
  id: 'host_programme_guests_desktop',
  routeIds: const <String>['hostProgramGuestsScreen'],
  device: CaptureDevice.auditDesktop,
  marketingFixtureKeys: const <String>['weddingsPilot.planner.guestsDesktop'],
  providerOverrides: plannerCaptureOverrides(),
  builder: (context) => plannerGuestsCapture(),
);
