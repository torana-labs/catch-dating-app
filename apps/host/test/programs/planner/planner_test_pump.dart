import 'package:catch_host_app/programs/planner/inbox/program_inbox_body.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_body.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_body.dart';
import 'package:catch_host_app/programs/planner/program_rooms_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const plannerPhone = Size(390, 2400);
const plannerDesktop = Size(1440, 900);

/// Pumps one provider-free planner body inside a screen at [size].
Future<void> pumpPlannerBody(
  WidgetTester tester,
  Widget body, {
  Size size = plannerPhone,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        // As their screens frame them: these bodies are panes that scroll
        // on their own, and the frame scrolls every other body.
        child:
            body is HostProgramRoomsBody ||
                body is HostProgramIdTrackerBody ||
                body is HostProgramInboxBody ||
                body is HostProgramLodgingBody
            ? CatchScreen.fixed(body: body)
            : CatchScreen(body: body),
      ),
    ),
  );
  await tester.pump();
}
