// Marketing capture `host_offsite_hotel_desk`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/marketing_offsite_staff.dart';

/// A company offsite's hotel desk: the cars on their way and who is in each.
final hostOffsiteHotelDeskCapture = ScreenCaptureEntry(
  id: 'host_offsite_hotel_desk',
  routeIds: const <String>['hostWorkHotelScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.host.offsiteHotelDesk',
  ],
  providerOverrides: marketingOffsiteOverrides(),
  builder: (context) => marketingOffsiteHotelDeskCapture(),
);
