// The live guide a host sets up, the groups and pairs they change by hand, the
// tools of an event that moves between stops, and a group lead's own board.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_sheet.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_participation_provider.dart';
import 'package:catch_host_app/live/live_tools_screen.dart';
import 'package:catch_host_app/programs/staff/staff_groups_screen.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/live/formats_fixtures.dart';

final _mixProfiles = [
  for (final (index, name) in mixNames.indexed)
    buildPublicProfile(uid: formatsUid(index), name: name),
];

final _crawlers = [
  for (final (index, name) in mixNames.take(5).indexed)
    EventAttendee(
      id: 'crawl-$index',
      eventId: crawlEvent.id,
      organizerId: crawlEvent.organizerId,
      displayName: name,
      searchName: name.toLowerCase(),
      source: EventAttendeeSource.hostImport,
      status: EventAttendeeStatus.checkedIn,
      createdAt: DateTime(2026, 11),
      updatedAt: DateTime(2026, 11),
    ),
];

class _Board extends Fake implements EventGroupDutyRepository {
  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) async =>
      groupDuties(groups: [groupDutyWire(withCheckpoint: true)]);
}

final hostAssistanceSetupCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_assistance_change_groups_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => EventSuccessGroupOverrideSheet(
      assignments: mixAssignments(),
      participantProfiles: _mixProfiles,
      onOverride: (_) async {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_change_pairs_sheet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    builder: (_) => EventSuccessRotationOverrideSheet(
      assignments: courtsAssignments(rounds: 2),
      participantProfiles: _mixProfiles,
      onOverride: (_) async {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_moving_event_tools',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      watchEventAttendeesProvider(
        crawlEvent.id,
      ).overrideWith((ref) => Stream.value(_crawlers)),
      eventGuestsAwayProvider(
        organizerId: crawlEvent.organizerId,
        eventId: crawlEvent.id,
      ).overrideWith(
        (ref) async => {'crawl-3': const EventParticipationOnBreak()},
      ),
    ],
    builder: (_) => HostLiveToolsScreen(event: crawlEvent),
  ),
  ScreenCaptureEntry(
    id: 'host_assistance_group_lead_board',
    routeIds: const <String>['hostWorkEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      appClockProvider.overrideWithValue(
        AppClock.custom(
          () => DateTime.fromMillisecondsSinceEpoch(departureNow),
        ),
      ),
      uidProvider.overrideWith((ref) => Stream.value(groupDutyStaff)),
      eventGroupDutyRepositoryProvider.overrideWithValue(_Board()),
    ],
    builder: (_) => const StaffGroupsScreen(
      organizerId: 'org-1',
      eventId: 'event-1',
      hasDoor: true,
    ),
  ),
];
