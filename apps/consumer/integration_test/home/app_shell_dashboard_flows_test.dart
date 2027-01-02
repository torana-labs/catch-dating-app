import 'package:catch_consumer_app/home/dashboard_home_body.dart';
import 'package:catch_pages/check_in/event_check_in_qr_viewport.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/consumer_app_shell.dart';

void main() {
  ensureAppShellTestBinding();

  testWidgets('dashboard next-event card opens event detail', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final run = event_helpers.buildEvent(
      id: 'run-1',
      organizerId: organizer.id,
      startTime: DateTime.now().add(const Duration(hours: 3)),
      meetingPoint: 'Carter Road Amphitheatre',
      bookedCount: 1,
    );

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        signedUpEvents: [run],
        eventViewerStates: [
          viewerFixture(
            eventId: run.id,
            organizerId: run.organizerId,
            admission: 'nativeParticipation',
          ),
        ],
      ),
    );

    await tester.tap(find.byKey(DashboardHomeBody.actionKey('viewEvent')));
    await pumpAppShellFrames(tester);

    expect(find.text('Carter Road Amphitheatre'), findsWidgets);
    expect(find.text('You’re in.'), findsOneWidget);
    await openManageBooking(tester);
    expect(find.text('Cancel booking'), findsOneWidget);
  });

  testWidgets('dashboard self check-in records attendance', (tester) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final run = event_helpers.buildEvent(
      id: 'check-in-run-1',
      organizerId: organizer.id,
      startTime: DateTime.now().add(const Duration(minutes: 5)),
      endTime: DateTime.now().add(const Duration(hours: 1)),
      meetingPoint: 'Carter Road Amphitheatre',
      bookedCount: 1,
    );
    // The dashboard lists guest event cards; after check-in it reads the one
    // event document for the celebration, so the event must be readable.
    final eventRepository = event_helpers.FakeEventRepository()
      ..fetchedEvent = run;

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        signedUpEvents: [run],
        eventRepository: eventRepository,
      ),
    );

    expect(find.byKey(DashboardHomeBody.actionKey('checkIn')), findsOneWidget);
    await tester.tap(find.byKey(DashboardHomeBody.actionKey('checkIn')));
    await tester.pump();
    final scanner = tester.widget<EventCheckInQrViewport>(
      find.byType(EventCheckInQrViewport),
    );
    scanner.onResult(
      const EventCheckInQrScan(
        EventCheckInQrScanResult.matchedVenueSession,
        venueSessionToken: 'signed-venue-session',
      ),
    );
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(eventRepository.selfCheckedInEventId, run.id);
    expect(
      eventRepository.selfCheckedInVenueSessionToken,
      'signed-venue-session',
    );
    expect(find.text('Checked in.'), findsOneWidget);
    expect(find.text('Checked in.'), findsOneWidget);
  });
}
