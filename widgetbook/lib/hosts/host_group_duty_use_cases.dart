import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/events/access/host_group_duty_section.dart';
import 'package:catch_host_app/events/access/host_group_duty_sheet.dart';
import 'package:catch_host_app/live/assistance/event_group_duty_board_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';
import 'package:widgetbook_workspace/utility/preview.dart';

const _doorPath = '[P1 product surfaces]/Host/Door';
const _staffPath = '[P1 product surfaces]/Host/Staff';

final _start = DateTime(2030, 6, 21, 7);
final _event = buildEvent(
  startTime: _start,
  endTime: _start.add(const Duration(hours: 2)),
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.socialRun),
);

@widgetbook.UseCase(
  name: 'One lead for a run',
  type: HostGroupDutySection,
  path: _doorPath,
)
Widget hostGroupDutySectionState(BuildContext context) =>
    WidgetbookFixtureScope(
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => _start)),
        watchEventProvider(_event.id).overrideWithValue(AsyncData(_event)),
        watchOrganizerProvider(
          _event.organizerId,
        ).overrideWithValue(const AsyncData(null)),
        eventGroupStaffProvider(
          organizerId: _event.organizerId,
          eventId: _event.id,
        ).overrideWithValue(
          AsyncData([
            EventGroupStaffDuty(
              uid: 'staff-1',
              displayName: 'Asha Menon',
              groupId: 'event:whole',
              duty: AssistanceGroupDuty.lead,
              expiresAt: _event.endTime
                  .add(const Duration(hours: 1))
                  .millisecondsSinceEpoch,
            ),
          ]),
        ),
      ],
      child: WidgetbookScrollCatalogFrame(
        title: 'HostGroupDutySection',
        catalogId: 'host.group_duty.section',
        children: [
          WidgetbookPageStateCard(
            label: 'Group staff',
            child: WidgetbookContentFrame(
              child: HostGroupDutySection(
                organizerId: _event.organizerId,
                eventId: _event.id,
              ),
            ),
          ),
        ],
      ),
    );

@widgetbook.UseCase(
  name: 'Two pace groups',
  type: HostGroupDutySheet,
  path: _doorPath,
)
Widget hostGroupDutySheetState(BuildContext context) =>
    const WidgetbookScrollCatalogFrame(
      title: 'HostGroupDutySheet',
      catalogId: 'host.group_duty.sheet',
      children: [
        WidgetbookPageStateCard(
          label: 'Give a group duty',
          child: WidgetbookUtilitySheetFrame(
            child: HostGroupDutySheet(
              paceGroups: true,
              groups: [
                (id: 'steady', label: 'Steady pace'),
                (id: 'easy', label: 'Easy pace'),
              ],
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Lead with one guest',
  type: EventGroupDutyBoardSection,
  path: _staffPath,
)
Widget eventGroupDutyBoardSectionState(BuildContext context) {
  final duties = groupDuties();
  return WidgetbookFixtureScope(
    overrides: const [],
    child: WidgetbookScrollCatalogFrame(
      title: 'EventGroupDutyBoardSection',
      catalogId: 'host.staff_groups.board',
      children: [
        WidgetbookPageStateCard(
          label: 'A lead and their group',
          child: WidgetbookContentFrame(
            child: EventGroupDutyBoardSection(
              group: duties.groups.single,
              eventEndsAt: duties.eventEndsAt,
            ),
          ),
        ),
      ],
    ),
  );
}
