// Marketing capture `host_formats_rules_first_time_fragment`: one widget cut out of `host_formats_rules_phone`, so its
// names and numbers are that screen's. One file per marketing capture keeps
// each capture's inputs to its own imports; see
// docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fragments.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_fragment.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_formats_rules_phone.dart';

final hostFormatsRulesFirstTimeFragmentCapture = ScreenCaptureEntry(
  id: 'host_formats_rules_first_time_fragment',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.fragmentPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.formatsRules.firstTimeRule',
  ],
  providerOverrides: hostFormatsRulesPhoneCapture.providerOverrides,
  builder: hostFormatsRulesPhoneCapture.builder,
  fragment: CaptureFragment(
    find: () => nearestFragment(
      find.text('Is this your first time with us?'),
      CatchSettingRow,
    ),
    padding: fragmentRowPadding,
  ),
);
