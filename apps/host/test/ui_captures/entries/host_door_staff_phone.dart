// Marketing capture `host_door_staff_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/events/access/event_door_screen.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/events_fixtures.dart' as events_fixtures;

const _request = events_fixtures.eventsRequest;

/// Door staff for one night: two whose access ends when the night does, and
/// one whose access the host has taken back.
final hostDoorStaffPhoneCapture = ScreenCaptureEntry(
  id: 'host_door_staff_phone',
  routeIds: const <String>['hostEventDoorAccessScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostOperations.event.doorStaff'],
  disableAnimations: true,
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    watchEventProvider(
      _request.eventId,
    ).overrideWithValue(AsyncData(events_fixtures.tonightEvent)),
    hostEventStaffRepositoryProvider.overrideWithValue(_DoorStaff()),
  ],
  // The staff list loads only once its field is open.
  drive: (tester) async {
    await tester.tap(
      find.byKey(const ValueKey<String>('host_event_staff_access_field')),
    );
    await pumpFeatureUi(tester);
  },
  builder: (context) => const HostEventDoorScreen(request: _request),
);

class _DoorStaff extends Fake implements HostEventStaffRepository {
  @override
  Future<HostEventStaffList> listStaff({
    required String organizerId,
    required String eventId,
  }) async => HostEventStaffList(
    eventId: eventId,
    members: [
      for (final (name, phone, status) in const [
        ('Meera Iyer', '4210', HostEventStaffStatus.active),
        ('Kabir Rao', '4188', HostEventStaffStatus.active),
        ('Zoya Merchant', '4163', HostEventStaffStatus.revoked),
      ])
        HostEventStaffMember(
          uid: 'staff-$phone',
          displayName: name,
          phoneLastFour: phone,
          status: status,
          expiresAt: events_fixtures.eventsDoors.add(const Duration(hours: 4)),
          revision: 1,
        ),
    ],
  );
}
