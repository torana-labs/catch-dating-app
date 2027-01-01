import 'package:catch_host_app/organizer/team/invite_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/organizer/organizer_fixtures.dart';
import '../../support/organizer/organizer_team_harness.dart';

final _add = teamKey('organizer-invite-add');

Future<void> _type(WidgetTester tester, String phone) async {
  await tester.enterText(
    find.descendant(
      of: teamKey('organizer-invite-phone'),
      matching: find.byType(TextField),
    ),
    phone,
  );
  await tester.pump();
}

void main() {
  testWidgets('someone is added with only what the owner turned on', (
    tester,
  ) async {
    final repository = await pumpOrganizerTeam(tester, at: teamInvitePath);
    await tapTeam(tester, _add);
    expect(repository.addedHostPhoneNumber, isNull);

    await _type(tester, '90000 00015');
    await tapTeam(tester, 'Door');
    await tapTeam(tester, _add);
    expect(repository.addedHostOrganizerId, lanternLane().id);
    expect(repository.addedHostPhoneNumber, '+919000000015');
    expect(repository.addedHostPermissions, {OrganizerPermission.door});
    expect(find.text('Added to your team'), findsOneWidget);
    expect(find.text('Invite someone'), findsOneWidget);
  });

  testWidgets('everything starts off', (tester) async {
    final repository = await pumpOrganizerTeam(tester, at: teamInvitePath);
    await _type(tester, '90000 00015');
    await tapTeam(tester, _add);
    expect(repository.addedHostPermissions, isEmpty);
  });

  test('a pasted number never gets its country code twice', () {
    for (final (typed, code, sent) in const [
      ('919000000015', '+91', '+919000000015'),
      ('9190000015', '+91', '+919190000015'),
      ('12015550123', '+1', '+12015550123'),
      ('(90000) 00015', '+91', '+919000000015'),
      ('090000 00015', '+91', '+919000000015'),
      // Brazil's area code 55 is not its country code again.
      ('55 99999 0001', '+55', '+5555999990001'),
    ]) {
      expect(organizerInvitePhone(typed, dialCode: code), sent, reason: typed);
    }
  });

  for (final (code, says) in const [
    ('not-found', 'No ${Brand.name} profile uses that number.'),
    ('already-exists', 'They’re already on your team.'),
    ('unavailable', 'That didn’t go through.'),
  ]) {
    testWidgets('a $code answer says why and keeps the form', (tester) async {
      final repository = await pumpOrganizerTeam(tester, at: teamInvitePath);
      repository.teamError = FirebaseFunctionsException(
        message: 'refused',
        code: code,
      );
      await _type(tester, '90000 00015');
      await tapTeam(tester, _add);
      expect(find.textContaining(says), findsOneWidget);
      expect(find.text('9000000015'), findsWidgets);
    });
  }

  test('the number takes the calling code unless typed', () {
    expect(
      organizerInvitePhone('90000 00015', dialCode: '+91'),
      '+919000000015',
    );
    expect(
      organizerInvitePhone('+44 7700 900123', dialCode: '+91'),
      '+447700900123',
    );
    expect(organizerInvitePhoneReady('+91123'), isFalse);
    expect(organizerInvitePhoneReady('+6591230001'), isTrue);
    expect(
      organizerInvitePhoneReady(
        organizerInvitePhone('447700900123', dialCode: '+91'),
      ),
      isFalse,
      reason: 'a foreign number is never sent as an Indian one',
    );
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await pumpOrganizerTeam(
      tester,
      at: teamInvitePath,
      size: const Size(320, 5000),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
