// Marketing capture `host_today_needs_you_fragment`: one widget cut out of `host_home_dashboard`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_home_dashboard.dart';

final hostTodayNeedsYouFragmentCapture = ScreenCaptureEntry(
  id: 'host_today_needs_you_fragment',
  routeIds: const <String>['hostTodayScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.todayDashboard.needsYou',
  ],
  providerOverrides: hostHomeDashboardCapture.providerOverrides,
  builder: hostHomeDashboardCapture.builder,
  fragment: CaptureFragment(
    find: () => find.byKey(const ValueKey<String>('host-today-applications')),
    padding: fragmentRowPadding,
  ),
);
