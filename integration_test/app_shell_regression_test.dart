import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/routing/shell/app_shell_keys.dart';
import 'package:catch_dating_app/swipes/presentation/swipe_keys.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apps/consumer/integration_test/support/consumer_app_shell.dart';

void main() {
  ensureAppShellTestBinding();

  testWidgets('club and event detail routes preserve analytics names', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final event = event_helpers.buildEvent(
      organizerId: organizer.id,
      startTime: DateTime.now().add(const Duration(hours: 3)),
    );
    final reporter = RecordingAnalyticsReporter();

    await pumpCatchAppShell(
      tester,
      initialRoute: Routes.exploreScreen.path,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        organizerEvents: {
          organizer.id: [event],
        },
        analytics: AppAnalytics(reporter: reporter, shouldCollect: true),
      ),
    );

    await tapOrganizerCard(tester, organizer);
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    await tapScheduleEvent(tester, event);
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(reporter.screenViews, contains(Routes.organizerDetailScreen.name));
    expect(reporter.screenViews, contains(Routes.eventDetailScreen.name));
  });

  testWidgets('the retired deck address opens the after-event screen', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final organizer = organizer_helpers.buildOrganizer();
    final attendedRun = event_helpers.buildEvent(
      id: 'attended-run-1',
      organizerId: organizer.id,
      startTime: DateTime.now().subtract(const Duration(hours: 11)),
      endTime: DateTime.now().subtract(const Duration(hours: 10)),
      checkedInCount: 2,
    );
    final candidate = event_helpers.buildPublicProfile(
      uid: 'runner-2',
      name: 'Taylor',
      gender: Gender.woman,
    );

    await pumpCatchAppShell(
      tester,
      initialRoute: Routes.swipeHubScreen.path,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [organizer],
        joinedOrganizerIds: {organizer.id},
        attendedEvents: [attendedRun],
        swipeCandidates: [candidate],
        publicProfiles: [candidate],
      ),
    );

    expect(find.byKey(AppShellKeys.navigationBar), findsOneWidget);

    await openRetiredSwipeDeckRoute(tester, attendedRun);
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(find.text('How was it?'), findsOneWidget);
    expect(find.byKey(SwipeKeys.afterEventPerson(candidate.uid)), findsOne);
    expect(find.byKey(AppShellKeys.navigationBar), findsNothing);
  });
}
