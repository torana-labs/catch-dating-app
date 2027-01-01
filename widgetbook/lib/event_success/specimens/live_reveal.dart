import 'package:catch_consumer_app/companion/reveal/event_success_attendee_reveal_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_countdown_indicator.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'EventSuccessCountdownIndicator',
  type: EventSuccessCountdownIndicator,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Live reveal components',
)
Widget eventSuccessStrictCountdownStageDial(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'EventSuccessCountdownIndicator',
      catalogId: 'Event Success reveal',
      children: [
        const EventSuccessCountdownIndicator(seconds: 9, progress: 0.4),
      ],
    );

@widgetbook.UseCase(
  name: 'EventSuccessAttendeeRevealSurface',
  type: EventSuccessAttendeeRevealSurface,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Live reveal components',
)
Widget eventSuccessStrictEventSuccessLiveRevealAttendeeCard(
  BuildContext context,
) => WidgetbookCatalogFrame(
  title: 'EventSuccessAttendeeRevealSurface',
  catalogId: 'Event Success reveal',
  children: [
    EventSuccessAttendeeRevealSurface(
      plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
      kind: EventSuccessRevealAssignmentKind.rotations,
      color: CatchSurfaceColor.courts,
      event: EventSuccessCompanionFixtures.racketEvent,
      assignment: EventSuccessCompanionFixtures.rotationAssignment,
      peerProfiles: EventSuccessCompanionFixtures.peers,
      peersLoading: false,
      optedOut: false,
      now: EventSuccessCompanionFixtures.racketStart,
    ),
  ],
);
