import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';
import '../support/organizer/organizer_team_harness.dart';

/// Team lists who is on it and sends the owner to a screen for each change.
void main() {
  testWidgets('the owner opens a host, and the invite', (tester) async {
    await pumpOrganizerTeam(
      tester,
      access: const OrganizerAccess(hosts: {organizerHostUid: []}),
    );
    expect(find.text('Nothing turned on'), findsOneWidget);

    await tapTeam(tester, 'Dev Patel');
    expect(find.text('What Dev can do'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await pumpFeatureUi(tester);

    await tapTeam(tester, teamKey('team-invite'));
    expect(find.text('Their phone number'), findsOneWidget);
  });

  testWidgets('a host has nothing to change here', (tester) async {
    await pumpOrganizerTeam(tester, uid: organizerHostUid);
    expect(find.text('Dev Patel'), findsOneWidget);
    expect(teamKey('team-invite'), findsNothing);
  });

  for (final at in [teamInvitePath, teamHostPath, teamHostAgentsPath]) {
    testWidgets('a host who follows a link to $at is told who to ask', (
      tester,
    ) async {
      await pumpOrganizerTeam(tester, at: at, uid: organizerHostUid);
      expect(find.text('Only the owner can change this'), findsOneWidget);
      expect(find.text('Ask Meher if you need to do more.'), findsOneWidget);
    });
  }

  for (final person in ['someone-gone', organizerOwnerUid]) {
    testWidgets('a link to $person has nobody to change', (tester) async {
      await pumpOrganizerTeam(tester, at: '/team/hosts/$person');
      expect(find.text('They’re not on your team anymore'), findsOneWidget);
      await tapTeam(tester, 'Back to team');
      expect(find.text('Dev Patel'), findsOneWidget);
    });
  }
}
