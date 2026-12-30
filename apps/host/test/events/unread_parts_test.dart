import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/access/event_share_body.dart';
import 'package:catch_host_app/events/event_close_out_body.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_publish_body.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/onboarding/setup_find_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_host_app/organizer/settings_body.dart';
import 'package:catch_host_app/organizer/settings_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_body.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';
import '../support/programs/planner_fixtures.dart';

/// A part of a screen that did not load says so and offers Try again. It never
/// says there is nothing, and never leaves a button that does nothing.
void main() {
  const offline = NetworkException('offline', 'No connection.');
  const failed = CatchAsyncState<void>.error(offline, StackTrace.empty);
  Finder key(String value) => find.byKey(ValueKey<String>(value));

  Future<void> retry(WidgetTester tester, String banner) async {
    expect(key(banner), findsOneWidget);
    await tester.tap(
      find.descendant(of: key(banner), matching: find.text('Try again')),
    );
  }

  testWidgets('Guests: requests that did not load are not an empty list', (
    tester,
  ) async {
    var retried = 0;
    Future<void> show(
      CatchAsyncState<void> requests,
      HostEventGuestList list,
    ) => pumpOrganizerBody(
      tester,
      HostEventGuestsBody(
        state: HostEventGuestsState(
          status: HostEventGuestsStatus.ready,
          requests: requests,
        ),
        list: list,
        onList: (_) {},
        onLetIn: (_) {},
        onOffer: (_) {},
        onMessageAll: () {},
        onDownload: () {},
        onRetry: () => retried++,
      ),
    );

    await show(failed, HostEventGuestList.asked);
    expect(find.text('Nobody is waiting for an answer'), findsNothing);
    await retry(tester, 'host-event-guests-requests-error');
    expect(retried, 1);

    await show(failed, HostEventGuestList.booked);
    expect(key('host-event-guests-requests-error'), findsNothing);

    await show(const CatchAsyncState.loading(), HostEventGuestList.asked);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Nobody is waiting for an answer'), findsNothing);

    await show(const CatchAsyncState.data(null), HostEventGuestList.asked);
    expect(find.text('Nobody is waiting for an answer'), findsOneWidget);
  });

  testWidgets('Door: the sentence and counts leave out unread requests', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      DoorBody(
        state: const DoorState(
          status: DoorStatus.content,
          filter: DoorFilter.asked,
          requests: failed,
        ),
        onFilter: (_) {},
        onSearch: (_) {},
        onGuestAction: (_) {},
        onScan: () {},
        onRetrySync: () {},
        onDiscardRefused: () {},
        onRetryReads: () => retried++,
      ),
    );
    expect(find.textContaining('asked to join'), findsNothing);
    await retry(tester, 'door-requests-error');
    expect(retried, 1);
  });

  testWidgets('Share: a private link that did not load is not a spinner', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostEventShareBody(
        link: null,
        linkError: offline,
        inviteLinksError: offline,
        inviteOnly: true,
        onCopy: () {},
        onShare: () {},
        onRetry: () => retried++,
      ),
    );
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    await retry(tester, 'host-event-share-link-error');
    await retry(tester, 'host-event-invite-links-error');
    expect(retried, 2);
  });

  testWidgets('Close-out: switches nobody has read are not shown as off', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostEventCloseOutBody(
        state: const HostEventCloseOutState(
          status: HostEventCloseOutStatus.ready,
          closeOutRead: failed,
          reportError: offline,
        ),
        marks: const {},
        onMark: (_, _) {},
        onOption: (_, _) {},
        onRetry: () => retried++,
      ),
    );
    expect(find.byType(CatchToggleInput), findsNothing);
    await retry(tester, 'host-event-close-out-options-error');
    await retry(tester, 'host-event-close-out-report-error');
    expect(retried, 2);
  });

  testWidgets('Settings: an unread profile cannot be edited over', (
    tester,
  ) async {
    final actions = <OrganizerSettingsAction>[];
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      OrganizerSettingsBody(
        state: const OrganizerSettingsState(
          profileRead: false,
          accountError: offline,
        ),
        onMessages: (_) {},
        onUsageSharing: (_) {},
        onAction: actions.add,
        onRetry: () => retried++,
      ),
    );
    expect(
      tester.widget<CatchIndexRow>(key('settings-row-name')).onTap,
      isNull,
    );
    expect(actions, isEmpty);
    await retry(tester, 'settings-account-error');
    expect(retried, 1);
  });

  testWidgets('Publish: a booking choice that is locked says why', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostEventPublishBody(
        state: const HostEventPublishState(
          status: HostEventPublishStatus.ready,
          bookingError: offline,
        ),
        onVisibility: (_) {},
        onRetry: () => retried++,
      ),
    );
    await retry(tester, 'host-event-publish-booking-error');
    expect(retried, 1);
  });

  testWidgets('Travel: cars that were not worked out are not no cars', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostProgramTravelBody(
        state: HostProgramTravelState(
          program: plannerTravel.program,
          roster: plannerTravel.roster,
          vendors: const [],
          planError: offline,
        ),
        onLink: (_) {},
        onOpenPickup: (_) {},
        onOpenHotel: (_) {},
        onOpenArrival: (_) {},
        onOpenDay: (_) {},
        onOpenDepartureDay: (_) {},
        onOpenVendor: (_) {},
        onOpenDesk: () {},
        onRetry: () => retried++,
      ),
    );
    await tester.ensureVisible(key('host-programme-cars-error'));
    await retry(tester, 'host-programme-cars-error');
    expect(retried, 1);
  });

  testWidgets('Travel: departures that did not load are not none', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostProgramTravelBody(
        state: HostProgramTravelState(
          program: plannerTravel.program,
          roster: plannerTravel.roster,
          plan: plannerTravel.plan,
          vendors: const [],
          departuresError: offline,
        ),
        onLink: (_) {},
        onOpenPickup: (_) {},
        onOpenHotel: (_) {},
        onOpenArrival: (_) {},
        onOpenDay: (_) {},
        onOpenDepartureDay: (_) {},
        onOpenVendor: (_) {},
        onOpenDesk: () {},
        onRetry: () => retried++,
      ),
    );
    expect(find.text('No departures yet.'), findsNothing);
    await tester.ensureVisible(key('host-programme-departures-error'));
    await retry(tester, 'host-programme-departures-error');
    expect(retried, 1);
  });

  testWidgets('Travel: car companies that did not load are not none', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostProgramTravelBody(
        state: HostProgramTravelState(
          program: plannerTravel.program,
          roster: plannerTravel.roster,
          plan: plannerTravel.plan,
          vendorsError: offline,
        ),
        onLink: (_) {},
        onOpenPickup: (_) {},
        onOpenHotel: (_) {},
        onOpenArrival: (_) {},
        onOpenDay: (_) {},
        onOpenDepartureDay: (_) {},
        onOpenVendor: (_) {},
        onOpenDesk: () {},
        onRetry: () => retried++,
      ),
    );
    await tester.ensureVisible(key('host-programme-vendors-error'));
    await retry(tester, 'host-programme-vendors-error');
    expect(retried, 1);
    expect(find.text('No car companies yet.'), findsNothing);
  });

  testWidgets('Setup: a failed search for your page is not "none found"', (
    tester,
  ) async {
    var retried = 0;
    await pumpOrganizerBody(
      tester,
      HostSetupFindBody(
        state: HostSetupState(
          draft: OrganizerDraft(savedAt: DateTime(2026, 12, 25)),
        ),
        cities: const [],
        onNameChanged: (_) {},
        onCityChanged: (_) {},
        onAreaChanged: (_) {},
        searchError: offline,
        onRetrySearch: () => retried++,
      ),
    );
    await retry(tester, 'host-setup-search-error');
    expect(retried, 1);
  });
}
