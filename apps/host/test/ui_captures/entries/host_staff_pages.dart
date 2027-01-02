import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/staff_captures.dart';

/// Taps [what] on the page, over the wedding-weekend fixture. It is on screen
/// already: scrolled to, a section would be measured under the top bar.
Future<void> Function(WidgetTester tester) _press(Finder what) =>
    (tester) async {
      await tester.tap(what);
      await pumpFeatureUi(tester);
    };

Finder _key(String value) => find.byKey(ValueKey<String>(value));

final hostStaffPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_staff_arrival_sheet',
    routeIds: const <String>['hostWorkArrivalsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostStaffCaptureOverrides(),
    drive: _press(_key('staff-arrival-mehra')),
    builder: (_) => hostStaffArrivalsCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_guest_sheet',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostStaffCaptureOverrides(),
    drive: _press(_key('staff-door-guest-mehra')),
    builder: (_) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_refused_sheet',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostStaffCaptureOverrides(outbox: staffRefusedOutbox()),
    drive: _press(_key('staff-door-guest-shah')),
    builder: (_) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_door_walk_in_sheet',
    routeIds: const <String>['hostWorkDoorScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostStaffCaptureOverrides(),
    drive: _press(find.text('Add a walk-in')),
    builder: (_) => hostStaffDoorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_staff_hotel_room_list',
    routeIds: const <String>['hostWorkHotelScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostStaffCaptureOverrides(),
    builder: (_) => hostStaffHotelRoomsCapture(),
  ),
];
