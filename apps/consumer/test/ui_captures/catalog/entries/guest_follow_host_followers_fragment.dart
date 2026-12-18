// Marketing capture `guest_follow_host_followers_fragment`: one widget cut out of `guest_follow_host`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'guest_follow_host.dart';

final guestFollowHostFollowersFragmentCapture = ScreenCaptureEntry(
  id: 'guest_follow_host_followers_fragment',
  routeIds: const <String>['organizerDetailScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.guest.followHost.followers',
  ],
  disableAnimations: guestFollowHostCapture.disableAnimations,
  providerOverrides: guestFollowHostCapture.providerOverrides,
  builder: guestFollowHostCapture.builder,
  fragment: CaptureFragment(
    find: () => nearestFragment(find.textContaining('followers'), CatchText),
    padding: fragmentCardPadding,
  ),
);
