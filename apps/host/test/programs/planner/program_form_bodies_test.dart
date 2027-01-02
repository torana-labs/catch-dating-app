import 'package:catch_host_app/programs/planner/program_create_body.dart';
import 'package:catch_host_app/programs/planner/program_setup_body.dart';
import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/program_create_state.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';
import 'planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a hotel marks only what Save can do without', (tester) async {
    expect(
      const HostProgramSetupDraft(
        name: 'Lakeview',
      ).readyFor(HostProgramSetupKind.hotel),
      isFalse,
    );
    await pumpPlannerBody(
      tester,
      HostProgramSetupBody(
        kind: HostProgramSetupKind.hotel,
        draft: const HostProgramSetupDraft(),
        revision: 0,
        onChanged: (_) {},
        onPickPlace: () {},
      ),
    );
    CatchTextField field(String id) => tester.widget<CatchTextField>(
      find.byKey(ValueKey<String>('host-programme-setup-$id-0')),
    );
    expect(field('name').optional, isFalse);
    expect(field('address').optional, isFalse);
    expect(field('contact').optional, isTrue);
  });

  testWidgets('the last day of a new program starts from its first', (
    tester,
  ) async {
    final picked = <(HostProgramCreateDay, DateTime)>[];
    final first = DateTime(plannerNow.year + 1, 2, 10);
    await pumpPlannerBody(
      tester,
      HostProgramCreateBody(
        values: ProgramCreateValues(timezone: 'Asia/Kolkata', startsAt: first),
        showErrors: false,
        locked: false,
        today: plannerNow,
        onKind: (_) {},
        onTitle: (_) {},
        onDay: (which, day) => picked.add((which, day)),
        onTimezone: (_) {},
      ),
    );
    final last = tester.widget<CatchDateField>(
      find.byKey(const ValueKey<String>('host-programme-create-last')),
    );
    expect(last.first, first);
    last.onChanged!(first);
    expect(picked.single, (HostProgramCreateDay.last, first));
  });
}
