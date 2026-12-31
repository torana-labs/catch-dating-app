// Marketing capture `host_door_offline_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../shared/door_capture.dart';

/// The door with no signal: three guests checked in on this phone, waiting to
/// sync.
final hostDoorOfflinePhoneCapture = ScreenCaptureEntry(
  id: 'host_door_offline_phone',
  routeIds: const <String>['hostEventRosterScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostMarketingIndia.host.doorOffline'],
  providerOverrides: [
    ...doorCaptureOverrides(
      outbox: CaptureHostAttendanceOutboxStore()
        ..entries = [
          for (final (index, id) in const ['dp', 'tm', 'nv'].indexed)
            HostAttendanceOutboxEntry(
              eventId: doorEvent.id,
              attendeeId: 'design-door-$id',
              desiredCheckedIn: true,
              expectedRevision: 1,
              clientOperationId: 'offline-$id',
              createdAt: doorNow.subtract(Duration(minutes: index)),
              status: HostAttendanceOutboxStatus.pending,
            ),
        ],
      connectivity: ConnectivityResult.none,
    ),
  ],
  builder: (context) => doorCapture(filter: DoorFilter.checkedIn),
);
