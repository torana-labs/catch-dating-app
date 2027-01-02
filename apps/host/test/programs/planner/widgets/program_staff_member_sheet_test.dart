import 'package:catch_host_app/programs/planner/widgets/program_staff_member_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/staff_invite_fixtures.dart';

void main() {
  testWidgets('a person is removed only once the planner says yes, and a '
      'failure stays on the sheet', (tester) async {
    var removals = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Builder(
            builder: (context) => CatchButton(
              label: 'Open',
              onPressed: () => showCatchBottomSheet<bool>(
                context: context,
                builder: (_) => HostProgramStaffMemberSheet(
                  member: plannerStaff.members.last,
                  onRemove: () async =>
                      removals++ == 0 ? 'Dev is still on the team.' : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    final sheet = find.byType(HostProgramStaffMemberSheet);

    Future<void> remove(String answer) async {
      await tester.tap(
        find.byKey(const ValueKey('host-programme-staff-remove')),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text(answer));
      await pumpFeatureUi(tester);
    }

    await remove('Cancel');
    expect(removals, 0);
    await remove('Remove');
    expect(find.text('Dev is still on the team.'), findsOneWidget);
    await remove('Remove');
    expect(removals, 2);
    expect(sheet, findsNothing);
  });
}
