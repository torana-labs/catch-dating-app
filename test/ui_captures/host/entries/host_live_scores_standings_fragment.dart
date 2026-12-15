// Marketing capture `host_live_scores_standings_fragment`: one widget cut out of `host_live_scores_phone`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_live_scores_phone.dart';

final hostLiveScoresStandingsFragmentCapture = ScreenCaptureEntry(
  id: 'host_live_scores_standings_fragment',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.liveScores.standings',
  ],
  providerOverrides: hostLiveScoresPhoneCapture.providerOverrides,
  builder: hostLiveScoresPhoneCapture.builder,
  fragment: CaptureFragment(
    find: () =>
        nearestFragment(find.text('Standings if you save now'), CatchSurface),
    padding: fragmentCardPadding,
  ),
);
