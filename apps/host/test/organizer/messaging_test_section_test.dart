import 'package:catch_host_app/organizer/messaging_test_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  testWidgets('a number typed the way it is dialled at home goes to the '
      'organizer’s own country', (tester) async {
    final sent = <String>[];
    await pumpOrganizerBody(
      tester,
      CatchPageBody.screen(
        child: OrganizerMessagingTestSection(
          note: 'We’ll send one message.',
          sendLabel: 'Send test',
          sending: false,
          dialCode: '+61',
          onSend: sent.add,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '0412 345 678');
    await tester.pump();
    await tester.tap(find.text('Send test'));
    expect(sent, ['+61412345678']);
  });
}
