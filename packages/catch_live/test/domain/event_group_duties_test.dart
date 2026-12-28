import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

EventGroupDuties _parse(Map<String, Object?> wire, {String uid = 'staff-1'}) =>
    EventGroupDuties.fromCallableData(
      wire,
      organizerId: 'org-1',
      eventId: 'event-1',
      actorUid: uid,
    );

void main() {
  test('every review of a duty reads as staff, never as a manager', () {
    final duties = _parse(
      groupDutiesWire(groups: [groupDutyWire(withCheckpoint: true)]),
    );
    final group = duties.group(groupDutyScope())!;
    expect(group.label, 'Steady pace');
    expect(group.progress.scope.asStaff, isTrue);
    expect(group.checkpoint!.scope.group.asStaff, isTrue);
    expect(group.guests.single.visit!.scope.group.asStaff, isTrue);
    expect(
      duties.group(
        EventAssistanceGroupScope(
          organizerId: 'org-1',
          eventId: 'event-1',
          groupId: 'steady',
        ),
      ),
      isNull,
    );
  });

  test('a sweep records arrivals and visits but never a departure', () {
    final group = groupDuties(
      groups: [groupDutyWire(duty: AssistanceGroupDuty.sweep)],
    ).groups.single;
    expect(group.allows(AssistanceGroupPermission.confirmDeparture), isFalse);
    expect(group.progress.canConfirm, isFalse);
    expect(group.allows(AssistanceGroupPermission.recordCheckpoint), isTrue);
    expect(
      group.allows(AssistanceGroupPermission.resolveAccountability),
      isTrue,
    );
  });

  test('refuses another event, another person and any extra field', () {
    final foreign = groupDutiesWire()
      ..['context'] = {
        'mode': 'live',
        'organizerId': 'org-1',
        'eventId': 'event-2',
      };
    final extra = groupDutyWire();
    (extra['guests']! as List<Map<String, Object?>>).single['phoneNumber'] =
        '+910000000000';
    expect(() => _parse(foreign), throwsFormatException);
    expect(
      () => _parse(groupDutiesWire(), uid: 'staff-2'),
      throwsFormatException,
    );
    expect(
      () => _parse(groupDutiesWire(groups: [extra])),
      throwsFormatException,
    );
    expect(() => _parse(groupDutiesWire(groups: [])), throwsFormatException);
  });
}
