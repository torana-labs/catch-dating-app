import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apps/consumer/integration_test/support/consumer_app_shell.dart';

void main() {
  ensureAppShellTestBinding();

  testWidgets(
    'public Explore discovery opens club details through the real route',
    (tester) async {
      final organizer = organizer_helpers.buildOrganizer();

      await pumpCatchAppShell(
        tester,
        initialRoute: Routes.exploreScreen.path,
        overrides: appShellTestOverrides(
          uid: null,
          user: null,
          organizers: [organizer],
        ),
      );

      await tapOrganizerCard(tester, organizer);
      await pumpAppShellFrames(tester);

      expect(find.text('Stride Social'), findsWidgets);
      expect(
        find.text('Morning runners who like easy city loops.'),
        findsOneWidget,
      );
      expect(find.text('Sign in to follow'), findsOneWidget);
    },
  );

  testWidgets('club detail joins through the membership action', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final organizersRepository = organizer_helpers.FakeOrganizersRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        organizersRepository: organizersRepository,
      ),
    );

    await openAppTab(tester, 'Explore');
    await tapOrganizerCard(tester, organizer);
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(OrganizerActionKeys.joinButton));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(organizersRepository.joinedOrganizerId, organizer.id);
  });

  testWidgets('club detail leaves through the membership action', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final organizersRepository = organizer_helpers.FakeOrganizersRepository();

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        organizersRepository: organizersRepository,
      ),
    );

    await openAppTab(tester, 'Explore');
    await tapOrganizerCard(tester, organizer);
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(OrganizerActionKeys.leaveButton));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(organizersRepository.leftOrganizerId, organizer.id);
  });

  testWidgets('club schedule opens an event detail route with booking CTA', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final run = event_helpers.buildEvent(
      id: 'run-1',
      organizerId: organizer.id,
      startTime: DateTime.now().add(const Duration(days: 1, hours: 2)),
      meetingPoint: 'Carter Road Amphitheatre',
      bookedCount: 2,
    );

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        organizerEvents: {
          organizer.id: [run],
        },
        eventViewerStates: [
          viewerFixture(eventId: run.id, organizerId: run.organizerId),
        ],
      ),
    );

    await openAppTab(tester, 'Explore');
    await tapOrganizerCard(tester, organizer);
    await pumpAppShellFrames(tester);
    await tapScheduleEvent(tester, run);

    expect(find.text('Carter Road Amphitheatre'), findsWidgets);
    expect(find.text('Join event'), findsOneWidget);
    expect(find.text('18 places left'), findsOneWidget);
  });
}
