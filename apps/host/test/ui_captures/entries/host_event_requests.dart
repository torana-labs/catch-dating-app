import 'package:catch_events/domain/event_request_pile.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/requests/guest_picks_controller.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';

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

/// The Guests view of one event: requests to join in the team's piles, and
/// several waiting guests picked to be offered places.
final hostEventRequestCaptures = <ScreenCaptureEntry>[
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
];

List<Override> _overrides(HostEventGuestPicks picks) => [
  ...requestOverrides(asked: _asked, waitlist: _waitlist),
  hostEventGuestPicksControllerProvider(
    requestsEvent.eventId,
  ).overrideWith(() => _Picks(picks)),
];

Widget _guests() => HostEventManageRouteScreen(
  organizerId: requestsEvent.organizerId,
  eventId: requestsEvent.eventId,
  initialSection: HostEventManageSection.guests,
  referenceNow: eventsNow,
);
