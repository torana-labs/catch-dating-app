import 'package:catch_events/domain/event_policy_defaults.dart';
import 'package:catch_host_app/organizer/event_policy_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  testWidgets('a host who can’t change prices has no demand pricing', (
    tester,
  ) async {
    final organizer = lanternLane();
    final defaults = organizer.hostDefaults.copyWith(
      eventPolicy: organizer.hostDefaults.eventPolicy.copyWith(
        admissionPreset: EventAdmissionDefaultPreset.balancedSingles,
      ),
    );
    for (final canPrice in [true, false]) {
      await pumpOrganizerBody(
        tester,
        CatchPageBody.screen(
          child: OrganizerEventPolicySection(
            city: organizer.location,
            defaults: defaults,
            canPrice: canPrice,
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        find.text('Price changes with demand'),
        canPrice ? findsOneWidget : findsNothing,
      );
      // Refunds have one home, on Event defaults itself.
      expect(find.text('Refunds when a guest cancels'), findsNothing);
    }
  });

  testWidgets('the policy card shows, and a failed save says why', (
    tester,
  ) async {
    final organizer = lanternLane();
    await pumpOrganizerBody(
      tester,
      CatchPageBody.screen(
        child: OrganizerEventPolicySection(
          city: organizer.location,
          defaults: organizer.hostDefaults,
          errorMessage: 'Could not save.',
          onChanged: (_) {},
        ),
      ),
    );

    expect(find.byKey(const ValueKey('event-policy-card')), findsOneWidget);
    expect(find.text('Could not save.'), findsOneWidget);
  });
}
