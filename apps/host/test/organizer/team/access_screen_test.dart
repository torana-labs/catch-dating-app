import 'dart:async';

import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_fixtures.dart';
import '../../support/organizer/organizer_team_harness.dart';

const _doorOnly = OrganizerAccess(
  hosts: {
    organizerHostUid: ['door'],
  },
  agentLimits: {
    organizerHostUid: ['door'],
  },
);

final _save = teamKey('organizer-access-save');

bool _isOn(WidgetTester tester, OrganizerPermission permission) => tester
    .widget<CatchToggleInput>(
      find.descendant(
        of: teamKey('access-${permission.name}'),
        matching: find.byType(CatchToggleInput),
      ),
    )
    .value!;

void main() {
  testWidgets('nothing is sent until Save, and the agents keep their limit', (
    tester,
  ) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    await tapTeam(tester, _save);
    expect(repository.permissionChanges, isEmpty);

    await tapTeam(tester, 'Message guests');
    expect(_isOn(tester, OrganizerPermission.guests), isTrue);
    expect(repository.permissionChanges, isEmpty);

    await tapTeam(tester, _save);
    final change = repository.permissionChanges.single;
    expect(change.uid, organizerHostUid);
    expect(change.permissions, {
      OrganizerPermission.door,
      OrganizerPermission.guests,
      OrganizerPermission.messages,
    });
    expect(change.agentPermissions, {OrganizerPermission.door});
    expect(find.text('Saved what Dev can do'), findsOneWidget);
    expect(find.text('Invite someone'), findsOneWidget);
  });

  testWidgets('turning on money asks first', (tester) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    await tapTeam(tester, 'Everything');
    await tapTeam(tester, _save);
    expect(find.text('Let Dev change how you get paid?'), findsOneWidget);
    await tapTeam(tester, inTeamDialog('Cancel'));
    expect(repository.permissionChanges, isEmpty);

    await tapTeam(tester, _save);
    await tapTeam(tester, inTeamDialog('Allow'));
    expect(
      repository.permissionChanges.single.permissions,
      OrganizerPermission.everything,
    );
  });

  testWidgets('a failed save says so and keeps the switches', (tester) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    repository.teamError = StateError('offline');
    await tapTeam(tester, 'Create and edit events');
    await tapTeam(tester, _save);
    expect(
      find.text('That didn’t save. Nothing has changed, so you can try again.'),
      findsOneWidget,
    );
    expect(_isOn(tester, OrganizerPermission.events), isTrue);

    repository.teamError = null;
    await tapTeam(tester, _save);
    expect(repository.permissionChanges, hasLength(1));
  });

  for (final (row, action) in [
    ('organizer-access-remove', 'Remove'),
    ('organizer-access-make-owner', 'Make owner'),
  ]) {
    testWidgets('a refused $action stays on the page, over its row', (
      tester,
    ) async {
      final repository = await pumpOrganizerTeam(
        tester,
        at: teamHostPath,
        access: _doorOnly,
      );
      repository.teamError = StateError('offline');
      final target = find.byKey(ValueKey<String>(row));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await pumpFeatureUi(tester);
      await tapTeam(tester, inTeamDialog(action));
      final said = find.byType(CatchLocalizedErrorBanner);
      expect(said, findsOneWidget);
      expect(
        tester.getBottomLeft(said).dy,
        lessThanOrEqualTo(tester.getTopLeft(target).dy),
      );
    });
  }

  testWidgets('nothing is saved for a host who is being removed', (
    tester,
  ) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    final answer = Completer<void>();
    repository.teamWait = answer.future;
    await tapTeam(tester, 'Create and edit events');
    final remove = find.byKey(const ValueKey('organizer-access-remove'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await pumpFeatureUi(tester);
    await tester.tap(inTeamDialog('Remove'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    await tester.tap(_save);
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    answer.complete();
    await pumpFeatureUi(tester);
    expect(repository.removedHostUid, organizerHostUid);
    expect(repository.permissionChanges, isEmpty);
  });

  testWidgets('hosts from before permissions are pointed out, and saving '
      'without a change settles them', (tester) async {
    final repository = await pumpOrganizerTeam(tester, at: teamHostPath);
    expect(find.text('Check what Dev can do'), findsOneWidget);
    for (final permission in OrganizerPermission.values) {
      expect(
        _isOn(tester, permission),
        OrganizerPermission.beforePermissions.contains(permission),
        reason: permission.name,
      );
    }
    await tapTeam(tester, _save);
    expect(
      repository.permissionChanges.single.permissions,
      OrganizerPermission.beforePermissions,
    );
  });

  testWidgets('going back asks before dropping changes', (tester) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    await tapTeam(tester, 'See sales');
    await tester.binding.handlePopRoute();
    await pumpFeatureUi(tester);
    await tapTeam(tester, inTeamDialog('Keep editing'));
    expect(_isOn(tester, OrganizerPermission.sales), isTrue);

    await tester.binding.handlePopRoute();
    await pumpFeatureUi(tester);
    await tapTeam(tester, inTeamDialog('Leave'));
    await pumpFeatureUi(tester);
    expect(find.text('Invite someone'), findsOneWidget);
    expect(repository.permissionChanges, isEmpty);
  });

  testWidgets('removing asks first, then goes back to the team', (
    tester,
  ) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    await tapTeam(tester, 'Remove from team');
    await tapTeam(tester, inTeamDialog('Cancel'));
    expect(repository.removedHostUid, isNull);

    await tapTeam(tester, 'Remove from team');
    expect(find.text('Remove Dev Patel?'), findsOneWidget);
    await tapTeam(tester, inTeamDialog('Remove'));
    expect(repository.removedHostUid, organizerHostUid);
    expect(find.text('Dev Patel removed.'), findsOneWidget);
    expect(find.text('Invite someone'), findsOneWidget);
  });

  testWidgets('making them the owner asks first', (tester) async {
    final repository = await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      access: _doorOnly,
    );
    await tapTeam(tester, 'Make owner');
    expect(find.text('Make Dev Patel the owner?'), findsOneWidget);
    await tapTeam(tester, inTeamDialog('Make owner'));
    expect(repository.transferredOwnershipUid, organizerHostUid);
    expect(find.text('Ownership transferred to Dev Patel.'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    await pumpOrganizerTeam(
      tester,
      at: teamHostPath,
      size: const Size(320, 5000),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
