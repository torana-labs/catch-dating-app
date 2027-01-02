import 'dart:async';

import 'package:catch_events/domain/event_request_pile.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_host_app/events/requests/guest_picks_controller.dart';
import 'package:catch_safety/data/organizer_guest_safety_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/event_request_fixtures.dart';
import '../../support/events/events_fixtures.dart';

const _asked = <String, RequestGuest>{
  'u-tara': (name: 'Tara Menon', pile: null),
  'u-dev': (name: 'Dev Pillai', pile: null),
  'u-sana': (name: 'Sana Iyer', pile: null),
  'u-meera': (name: 'Meera Joshi', pile: EventRequestPile.letIn),
  'u-kabir': (name: 'Kabir Anand', pile: EventRequestPile.letIn),
  'u-leela': (name: 'Leela Shah', pile: EventRequestPile.maybe),
  'u-rohan': (name: 'Rohan Das', pile: EventRequestPile.notNow),
};

const _waitlist = <String, String>{
  'u-anil': 'Anil Rao',
  'u-bina': 'Bina Seth',
  'u-chetan': 'Chetan Gill',
  'u-divya': 'Divya Nair',
};

class _Picks extends HostEventGuestPicksController {
  _Picks(this._picks);

  final HostEventGuestPicks _picks;

  @override
  HostEventGuestPicks build(String eventId) => _picks;
}

/// Three people the organizer blocked, one of them without a name.
class _Blocked extends Fake implements OrganizerGuestSafetyRepository {
  @override
  Future<List<OrganizerGuestBlock>> listGuestBlocks(String organizerId) async =>
      [
        _block('u-vikram', 'Vikram Sethi', DateTime(2026, 10, 24)),
        _block('u-neel', 'Neel Bhatt', DateTime(2026, 9, 12)),
        _block('u-left', null, DateTime(2025, 12, 12)),
      ];

  OrganizerGuestBlock _block(String uid, String? name, DateTime at) =>
      OrganizerGuestBlock(
        uid: uid,
        displayName: name,
        blockedByUid: 'host-1',
        createdAt: at,
      );
}

/// One event on a tablet, and its Guests view: requests to join in the team's piles,
/// several waiting guests picked to be offered places, and the people the
/// organizer blocked, which its menu opens.
final hostEventRequestCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_event_tablet',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.auditTablet,
    disableAnimations: true,
    providerOverrides: _overrides(const HostEventGuestPicks()),
    builder: (_) => _page(HostEventManageSection.setup),
  ),
  ScreenCaptureEntry(
    id: 'host_event_requests',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      const HostEventGuestPicks(list: HostEventGuestList.asked),
    ),
    builder: (_) => _guests(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_requests_picking',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      const HostEventGuestPicks(
        list: HostEventGuestList.asked,
        picked: {'u-tara', 'u-sana'},
      ),
    ),
    builder: (_) => _guests(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_waitlist_picking',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      const HostEventGuestPicks(
        list: HostEventGuestList.waitlist,
        picked: {'u-anil', 'u-chetan'},
      ),
    ),
    builder: (_) => _guests(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_guests',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: [
      ..._overrides(const HostEventGuestPicks()),
      organizerGuestSafetyRepositoryProvider.overrideWithValue(_Blocked()),
    ],
    builder: (_) => _guests(),
    drive: _openBlocked,
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_guests_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: [
      ..._overrides(const HostEventGuestPicks()),
      organizerGuestSafetyRepositoryProvider.overrideWithValue(_StillReading()),
    ],
    builder: (_) => _guests(),
    drive: _openBlocked,
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_guests_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: [
      ..._overrides(const HostEventGuestPicks()),
      organizerGuestSafetyRepositoryProvider.overrideWithValue(_Unreadable()),
    ],
    builder: (_) => _guests(),
    drive: _openBlocked,
  ),
];

List<Override> _overrides(HostEventGuestPicks picks) => [
  ...requestOverrides(asked: _asked, waitlist: _waitlist),
  hostEventGuestPicksControllerProvider(
    requestsEvent.eventId,
  ).overrideWith(() => _Picks(picks)),
];

Widget _guests() => _page(HostEventManageSection.guests);

Widget _page(HostEventManageSection section) => HostEventManageRouteScreen(
  organizerId: requestsEvent.organizerId,
  eventId: requestsEvent.eventId,
  initialSection: section,
  referenceNow: eventsNow,
);

Future<void> _openBlocked(WidgetTester tester) async {
  await tester.tap(find.byType(CatchActionMenu<HostEventWorkspaceAction>));
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Blocked guests'));
  // A list that is still read never stops moving.
  await pumpFeatureUiFor(tester, const Duration(seconds: 1));
}

class _StillReading extends Fake implements OrganizerGuestSafetyRepository {
  @override
  Future<List<OrganizerGuestBlock>> listGuestBlocks(String organizerId) =>
      Completer<List<OrganizerGuestBlock>>().future;
}

class _Unreadable extends Fake implements OrganizerGuestSafetyRepository {
  @override
  Future<List<OrganizerGuestBlock>> listGuestBlocks(String organizerId) async =>
      throw StateError('unavailable');
}
