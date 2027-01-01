import 'package:catch_host_app/events/access/host_event_staff_grant_sheet.dart';
import 'package:catch_host_app/events/access/host_event_staff_section.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';
import 'package:widgetbook_workspace/utility/preview.dart';

const _path = '[P1 product surfaces]/Host/Door';

@widgetbook.UseCase(
  name: 'Two people at the door',
  type: HostEventStaffSection,
  path: _path,
)
Widget hostEventStaffSectionState(BuildContext context) =>
    WidgetbookFixtureScope(
      overrides: [
        hostEventStaffRepositoryProvider.overrideWithValue(_DoorStaff()),
        watchOrganizerProvider(
          'organizer-preview',
        ).overrideWithValue(const AsyncData(null)),
      ],
      child: const WidgetbookScrollCatalogFrame(
        title: 'HostEventStaffSection',
        catalogId: 'host.event_staff.section',
        children: [
          WidgetbookPageStateCard(
            label: 'Event staff',
            child: WidgetbookContentFrame(
              child: HostEventStaffSection(
                organizerId: 'organizer-preview',
                eventId: 'event-preview',
              ),
            ),
          ),
        ],
      ),
    );

@widgetbook.UseCase(
  name: 'Phone number and access window',
  type: HostEventStaffGrantSheet,
  path: _path,
)
Widget hostEventStaffGrantSheetState(BuildContext context) =>
    const WidgetbookScrollCatalogFrame(
      title: 'HostEventStaffGrantSheet',
      catalogId: 'host.event_staff.grant_sheet',
      children: [
        WidgetbookPageStateCard(
          label: 'Grant door access',
          child: WidgetbookUtilitySheetFrame(child: HostEventStaffGrantSheet()),
        ),
      ],
    );

class _DoorStaff implements HostEventStaffRepository {
  @override
  Future<HostEventStaffList> listStaff({
    required String organizerId,
    required String eventId,
  }) async => HostEventStaffList(
    eventId: eventId,
    members: [
      for (final (name, phone, status) in const [
        ('Meera Iyer', '4210', HostEventStaffStatus.active),
        ('Zoya Merchant', '4163', HostEventStaffStatus.revoked),
      ])
        HostEventStaffMember(
          uid: 'staff-$phone',
          displayName: name,
          phoneLastFour: phone,
          status: status,
          expiresAt: DateTime(2030, 6, 21, 11),
          revision: 1,
        ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
