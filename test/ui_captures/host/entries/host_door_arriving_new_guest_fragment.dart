// Marketing capture `host_door_arriving_new_guest_fragment`: one widget cut out of `host_door_arriving`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_door_arriving.dart';

final hostDoorArrivingNewGuestFragmentCapture = ScreenCaptureEntry(
  id: 'host_door_arriving_new_guest_fragment',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.doorArriving.newGuest',
  ],
  providerOverrides: hostDoorArrivingCapture.providerOverrides,
  builder: hostDoorArrivingCapture.builder,
  fragment: CaptureFragment(
    find: () => find.byKey(const ValueKey<String>('door-guest-design-door-dp')),
    padding: fragmentRowPadding,
  ),
);
