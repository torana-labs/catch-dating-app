import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';

const _host = OrganizerMember(
  isOwner: false,
  can: {OrganizerPermission.door},
  ownerName: 'Meher',
);

void main() {
  testWidgets('says what is off and who can turn on which switch', (
    tester,
  ) async {
    await pumpOrganizerBody(
      tester,
      const OrganizerLockedBody(
        member: _host,
        permission: OrganizerPermission.guests,
      ),
    );
    expect(find.text('You can’t see guests yet'), findsOneWidget);
    expect(
      find.text('Ask Meher to turn on “See guests and their answers” for you.'),
      findsOneWidget,
    );
  });

  testWidgets('a screen that is the owner’s alone says so', (tester) async {
    await pumpOrganizerBody(tester, const OrganizerLockedBody(member: _host));
    expect(find.text('Only the owner can see this'), findsOneWidget);
  });

  testWidgets('while permissions are read it refuses nothing', (tester) async {
    await pumpOrganizerBody(
      tester,
      const OrganizerLockedBody(
        member: OrganizerMember(
          isOwner: false,
          can: {},
          ownerName: 'Meher',
          pending: true,
        ),
        permission: OrganizerPermission.guests,
      ),
    );
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    expect(find.byType(CatchEmptyState), findsNothing);
  });
}
