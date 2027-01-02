import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/widgets/create_editor_rail.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// On a wide window the event editor shows one of its steps at a time: opens
/// [step]. On a phone every step stands on the one page.
Future<void> openEditorStep(WidgetTester tester, CreateStep step) async {
  final rail = find.byType(CreateStepRail);
  if (rail.evaluate().isEmpty) return;
  tester
      .widget<CatchTimelineList>(
        find.descendant(of: rail, matching: find.byType(CatchTimelineList)),
      )
      .steps
      .singleWhere(
        (entry) =>
            entry.title ==
            tester.element(rail).l10n.hostCreateRailTitle(step: step.name),
      )
      .onTap!();
  await pumpFeatureUi(tester);
}
