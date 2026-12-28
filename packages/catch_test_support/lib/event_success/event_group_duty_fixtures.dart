import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_test_support/event_success/event_assistance_accountability_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_checkpoint_fixtures.dart';
import 'package:catch_test_support/event_success/event_assistance_departure_fixtures.dart';

const groupDutyStaff = 'staff-1';

EventAssistanceGroupScope groupDutyScope([String groupId = 'steady']) =>
    EventAssistanceGroupScope(
      organizerId: 'org-1',
      eventId: 'event-1',
      groupId: groupId,
      asStaff: true,
    );

/// One group as `getEventGroupDuties` sends it.
Map<String, Object?> groupDutyWire({
  String groupId = 'steady',
  String? label = 'Steady pace',
  AssistanceGroupDuty duty = AssistanceGroupDuty.lead,
  Map<String, String> guests = const {'guest-1': 'Asha Menon'},
  bool sweeps = true,
  String disposition = 'unresolved',
  bool withCheckpoint = false,
  String actorUid = groupDutyStaff,
}) {
  final scope = groupDutyScope(groupId);
  final leads = duty != AssistanceGroupDuty.sweep;
  return {
    'groupId': groupId,
    'label': label,
    'duty': duty.name,
    'validUntil': departureNow + 3600000,
    'progress': departureResponse(
      actorUid: actorUid,
      scope: scope,
      authority: leads ? 'canConfirm' : 'readOnly',
      reporter: 'selfOnly',
      validUntil: departureNow + 3600000,
    ),
    'checkpoint': withCheckpoint
        ? checkpointWire(
            scope: EventAssistanceCheckpointScope(
              group: scope,
              checkpoint: checkpointScope.checkpoint,
            ),
          )
        : null,
    'guests': [
      for (final MapEntry(key: id, value: name) in guests.entries)
        {
          'attendeeId': id,
          'displayName': name,
          'accountability': sweeps
              ? accountabilityWire(
                  scope: EventAssistanceAccountabilityScope(
                    group: scope,
                    attendeeId: id,
                  ),
                  disposition: disposition,
                  revision: disposition == 'unresolved' ? 0 : 1,
                )
              : null,
        },
    ],
  };
}

Map<String, Object?> groupDutiesWire({
  List<Map<String, Object?>>? groups,
  String? eventTitle = 'Lakeside run',
}) => {
  'context': groupDutyScope().context,
  'eventTitle': eventTitle,
  'eventEndsAt': departureNow + 1800000,
  'serverTime': departureNow,
  'groups': groups ?? [groupDutyWire()],
};

EventGroupDuties groupDuties({
  List<Map<String, Object?>>? groups,
  String? eventTitle = 'Lakeside run',
}) => EventGroupDuties.fromCallableData(
  groupDutiesWire(groups: groups, eventTitle: eventTitle),
  organizerId: 'org-1',
  eventId: 'event-1',
  actorUid: groupDutyStaff,
);
