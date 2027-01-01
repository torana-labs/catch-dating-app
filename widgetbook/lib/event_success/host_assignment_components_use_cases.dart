import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_round_section.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_sheet.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_round_section.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_sheet.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/widgetbook_harness.dart';

final List<EventSuccessAssignmentGuest> _guests = [
  (
    uid: EventSuccessCompanionFixtures.viewerUid,
    name: EventSuccessCompanionFixtures.viewer.name,
    photoUrl: null,
  ),
  for (final peer in EventSuccessCompanionFixtures.peers)
    (uid: peer.uid, name: peer.name, photoUrl: null),
];

@widgetbook.UseCase(
  name: 'Ready',
  type: EventSuccessGroupOverrideSheet,
  path: '[P1 product surfaces]/Event Success/Assignment components',
)
Widget eventSuccessStrictGroupOverrideSheet(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessGroupOverrideSheet',
      catalogId: 'Event Success assignments',
      children: [
        EventSuccessGroupOverrideSheet(
          assignments: [EventSuccessCompanionFixtures.microPodAssignment],
          participantProfiles: EventSuccessCompanionFixtures.peers,
          onOverride: (_) async {},
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Ready',
  type: EventSuccessRotationOverrideSheet,
  path: '[P1 product surfaces]/Event Success/Assignment components',
)
Widget eventSuccessStrictRotationOverrideSheet(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessRotationOverrideSheet',
      catalogId: 'Event Success assignments',
      children: [
        EventSuccessRotationOverrideSheet(
          assignments: [EventSuccessCompanionFixtures.rotationAssignment],
          participantProfiles: EventSuccessCompanionFixtures.peers,
          onOverride: (_) async {},
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Ready',
  type: EventSuccessGroupOverrideRoundSection,
  path: '[P1 product surfaces]/Event Success/Assignment components',
)
Widget eventSuccessStrictGroupOverrideRoundEditor(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessGroupOverrideRoundSection',
      catalogId: 'Event Success assignments',
      children: [
        EventSuccessGroupOverrideRoundSection(
          round: GroupOverrideRoundDraft(
            roundIndex: 0,
            groups: [
              GroupOverrideUnitDraft(
                label: 'Pod A',
                memberUids: [
                  EventSuccessCompanionFixtures.viewerUid,
                  EventSuccessCompanionFixtures.peerUid,
                ],
              ),
            ],
          ),
          guests: _guests,
          onChanged: () {},
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Ready',
  type: EventSuccessGroupMembersSection,
  path: '[P1 product surfaces]/Event Success/Assignment components',
)
Widget eventSuccessStrictGroupOverrideMembers(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessGroupMembersSection',
      catalogId: 'Event Success assignments',
      children: [
        EventSuccessGroupMembersSection(
          title: 'Pod A',
          guests: _guests,
          onGuest: (_) {},
          onRemove: () {},
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Ready',
  type: EventSuccessRotationOverrideRoundSection,
  path: '[P1 product surfaces]/Event Success/Assignment components',
)
Widget eventSuccessStrictRotationOverrideRoundEditor(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessRotationOverrideRoundSection',
      catalogId: 'Event Success assignments',
      children: [
        EventSuccessRotationOverrideRoundSection(
          round: RotationOverrideRoundDraft(
            roundIndex: 0,
            pairings: [
              RotationOverridePairDraft(
                uidA: EventSuccessCompanionFixtures.viewerUid,
                uidB: EventSuccessCompanionFixtures.peerUid,
              ),
            ],
          ),
          guests: _guests,
          onChanged: () {},
        ),
      ],
    );
