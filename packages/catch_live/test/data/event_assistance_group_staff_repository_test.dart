import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/event_success/event_assistance_participation_fixtures.dart';

final _scope = EventAssistanceGroupScope(
  organizerId: 'org-1',
  eventId: 'event-1',
  groupId: 'steady',
);

Map<String, Object?> _view() => {
  'outcome': 'read',
  'operationRevision': null,
  'view': {
    'context': _scope.context,
    'groupId': _scope.groupId,
    'uid': 'staff-1',
    'revision': 3,
    'sourceHash': 'a' * 64,
  },
};

void main() {
  test('lists live grants only, one row per group', () async {
    final firestore = FakeFirebaseFirestore();
    Future<void> grant(String uid, String status, String event) =>
        firestore.collection('eventStaffGrants').doc('${event}__$uid').set({
          'eventId': event,
          'organizerId': 'org-1',
          'uid': uid,
          'displayName': 'Asha Menon',
          'status': status,
          'updatedAt': Timestamp.fromMillisecondsSinceEpoch(1000),
          'groupDuties': [
            for (final group in ['steady', 'easy'])
              {'groupId': group, 'duty': 'pacer', 'expiresAtMillis': 5000},
          ],
        });
    await grant('staff-1', 'active', 'event-1');
    await grant('staff-2', 'revoked', 'event-1');
    await grant('staff-3', 'active', 'event-2');

    final duties = await EventAssistanceGroupStaffRepository(
      ParticipationTestFunctions(),
      firestore,
    ).watch(organizerId: 'org-1', eventId: 'event-1').first;

    expect(
      [for (final duty in duties) (duty.uid, duty.groupId)],
      [('staff-1', 'steady'), ('staff-1', 'easy')],
    );
    expect(duties.first.duty, AssistanceGroupDuty.pacer);
  });

  test('saves against the grant it just read, without a phone for known '
      'staff', () async {
    final functions = ParticipationTestFunctions()..response = _view();
    final repository = EventAssistanceGroupStaffRepository(
      functions,
      FakeFirebaseFirestore(),
    );
    await repository.save(
      scope: _scope,
      person: const EventGroupStaffKnown('staff-1'),
      decision: const AssistanceRemoveGroupDuty(),
      requestId: 'group-staff:1',
    );

    expect(
      [for (final call in functions.calls) call.name],
      ['getEventAssistanceGroupStaff', 'setEventAssistanceGroupStaff'],
    );
    expect((functions.calls.first.input! as Map)['uid'], 'staff-1');
    expect(functions.calls.last.input, {
      'context': _scope.context,
      'groupId': 'steady',
      'phoneNumber': null,
      'expectedUid': 'staff-1',
      'expectedRevision': 3,
      'expectedSourceHash': 'a' * 64,
      'requestId': 'group-staff:1',
      'decision': {'kind': 'remove'},
    });
  });

  test('a duty opens 14 days before it ends and closes an hour after the '
      'event', () {
    final window = AssistanceGroupDutyWindow(DateTime(2026, 12, 20, 21));
    expect(window.endsAt, DateTime(2026, 12, 20, 22));
    expect(window.opensAt, DateTime(2026, 12, 6, 22));
    expect(window.closedAt(DateTime(2026, 12, 20, 21, 59)), isFalse);
    expect(window.closedAt(DateTime(2026, 12, 20, 22)), isTrue);
    expect(
      assistanceGroupDutiesFor(paceGroup: false),
      isNot(contains(AssistanceGroupDuty.pacer)),
    );
  });
}
