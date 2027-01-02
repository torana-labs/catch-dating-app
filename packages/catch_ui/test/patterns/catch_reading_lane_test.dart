import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  testWidgets('the title card and the dock stand in the lane of their page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 1366);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> pump(Widget body) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            child: CatchScreen(
              topBar: const CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Door access',
              ),
              titleCard: const CatchTitleCard(line: '24 guests'),
              dock: CatchDock(
                primary: CatchDockAction(label: 'Save', onPressed: () {}),
              ),
              body: body,
            ),
          ),
        ),
      );
      await pumpUi(tester);
    }

    Rect card() => tester.getRect(
      find
          .ancestor(
            of: find.text('24 guests'),
            matching: find.byType(CatchSection),
          )
          .first,
    );
    Rect dock() => tester.getRect(
      find.descendant(
        of: find.byType(CatchDock),
        matching: find.byType(CatchSurface),
      ),
    );
    Widget page(CatchPageBodySize lane) =>
        CatchPageBody.sections(const [Text('Body')], lane: lane);

    for (final (lane, width) in const [
      (CatchPageBodySize.reading, GeneratedCatchLayoutTokens.paneLane),
      (CatchPageBodySize.full, 1024 - 2 * 48.0),
      (CatchPageBodySize.reading, GeneratedCatchLayoutTokens.paneLane),
    ]) {
      await pump(page(lane));
      expect(card().width, width, reason: '$lane');
      expect(dock().width, width, reason: '$lane');
      expect(card().center.dx, 512);
      expect(dock().center.dx, 512);
    }

    // A pane speaks for itself, not for the page.
    await pump(
      SizedBox(
        height: 400,
        child: CatchPane(child: page(CatchPageBodySize.reading)),
      ),
    );
    expect(dock().width, 1024 - 2 * 48.0);
  });
}
