import 'package:catch_consumer_app/companion/reveal/event_success_attendee_reveal_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class LiveRevealCoverageStates extends StatelessWidget {
  const LiveRevealCoverageStates({super.key});

  @override
  Widget build(BuildContext context) {
    final now = EventSuccessCompanionFixtures.racketStart.subtract(
      const Duration(seconds: 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventSuccessAttendeeRevealSurface(
          color: CatchSurfaceColor.courts,
          event: EventSuccessCompanionFixtures.racketEvent,
          plan: EventSuccessCompanionFixtures.revealUnlockedPlan,
          kind: EventSuccessRevealAssignmentKind.rotations,
          assignment: EventSuccessCompanionFixtures.rotationAssignment,
          peerProfiles: const [EventSuccessCompanionFixtures.peer],
          peersLoading: false,
          optedOut: false,
          now: now,
        ),
      ],
    );
  }
}
