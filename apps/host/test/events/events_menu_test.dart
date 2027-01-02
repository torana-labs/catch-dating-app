import 'package:catch_host_app/events/events_menu.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  for (final canChange in [true, false]) {
    testWidgets('${canChange ? 'someone who runs events' : 'anyone else'} '
        'opens ${canChange ? 'the defaults, the guide and' : 'only'} '
        'a rehearsal', (tester) async {
      await pumpOrganizerBody(
        tester,
        HostEventsMenu(organizerId: 'lantern', canChangeEvents: canChange),
      );
      await tester.tap(find.byType(HostEventsMenu));
      await pumpFeatureUi(tester);
      expect(find.text('Start a practice run'), findsOneWidget);
      for (final label in ['Event defaults', 'Live event guide']) {
        expect(find.text(label), canChange ? findsOneWidget : findsNothing);
      }
    });
  }
}
