import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/staff_captures.dart';

/// A staff page after a tap on [press], over the wedding-weekend fixture.
ScreenCaptureEntry _pressed(
  String id,
  String routeId,
  Widget Function() page, {
  Finder? press,
}) => ScreenCaptureEntry(
  id: id,
  routeIds: [routeId],
  device: CaptureDevice.claudePhone390,
  disableAnimations: true,
  providerOverrides: hostStaffCaptureOverrides(),
  drive: press == null
      ? null
      : (tester) async {
          await tester.ensureVisible(press);
          await tester.tap(press);
          await pumpFeatureUi(tester);
        },
  builder: (_) => page(),
);

Finder _key(String value) => find.byKey(ValueKey<String>(value));

final hostStaffPageCaptures = <ScreenCaptureEntry>[
  _pressed(
    'host_staff_arrival_sheet',
    'hostWorkArrivalsScreen',
    hostStaffArrivalsCapture,
    press: _key('staff-arrival-mehra'),
  ),
  _pressed(
    'host_staff_door_guest_sheet',
    'hostWorkDoorScreen',
    hostStaffDoorCapture,
    press: _key('staff-door-guest-mehra'),
  ),
  _pressed(
    'host_staff_door_walk_in_sheet',
    'hostWorkDoorScreen',
    hostStaffDoorCapture,
    press: find.text('Add a walk-in'),
  ),
  _pressed(
    'host_staff_hotel_room_list',
    'hostWorkHotelScreen',
    hostStaffHotelRoomsCapture,
  ),
];
