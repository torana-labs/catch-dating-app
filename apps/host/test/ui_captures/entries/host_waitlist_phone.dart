// Marketing capture `host_waitlist_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/requests/guest_picks_controller.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/events/event_request_fixtures.dart';
import '../../support/events/events_fixtures.dart';

/// A paid night with two places back and five people waiting: the host has
/// picked the first two to offer them.
final hostWaitlistPhoneCapture = ScreenCaptureEntry(
  id: 'host_waitlist_phone',
  routeIds: const <String>['hostAppEventManageScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostOperations.event.waitlist'],
  disableAnimations: true,
  providerOverrides: [
    ...requestOverrides(
      asked: const {},
      waitlist: const {
        'u-anil': 'Anil Rao',
        'u-bina': 'Bina Seth',
        'u-chetan': 'Chetan Gill',
        'u-divya': 'Divya Nair',
        'u-esha': 'Esha Kulkarni',
      },
      capacity: 16,
      priceInPaise: 49900,
    ),
    hostEventGuestPicksControllerProvider(
      requestsEvent.eventId,
    ).overrideWith(_Picks.new),
  ],
  builder: (_) => HostEventManageRouteScreen(
    organizerId: requestsEvent.organizerId,
    eventId: requestsEvent.eventId,
    initialSection: HostEventManageSection.guests,
    referenceNow: eventsNow,
  ),
);

class _Picks extends HostEventGuestPicksController {
  @override
  HostEventGuestPicks build(String eventId) => const HostEventGuestPicks(
    list: HostEventGuestList.waitlist,
    picked: {'u-anil', 'u-bina'},
  );
}
