import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets(
    'a page of panes keeps its heading and shows a list as it loads',
    (tester) async {
      var left = false;
      await pumpPlannerBody(
        tester,
        HostProgramStateBody.pane(
          title: 'Rooms',
          status: HostProgramStatus.loading,
          onBack: () => left = true,
          onRetry: () {},
        ),
      );
      expect(find.text('Rooms'), findsOneWidget);
      expect(find.byType(CatchLoadingIndicator), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CatchSkeleton),
          matching: find.text(CatchSkeleton.samplePersonName),
        ),
        findsWidgets,
      );
      await tester.tap(find.byType(CatchIconAction));
      expect(left, isTrue);
    },
  );
}
