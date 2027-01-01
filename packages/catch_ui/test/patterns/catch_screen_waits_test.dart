import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  testWidgets('while the dock saves the page takes no taps and still scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var taps = 0;
    Future<void> pump({required bool saving, bool waits = true}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            size: CatchWindowSize.compact,
            child: CatchScreen(
              dock: CatchDock(
                pageWaits: waits,
                primary: CatchDockAction(
                  label: 'Save',
                  loading: saving,
                  onPressed: () {},
                ),
              ),
              body: Column(
                children: [
                  CatchButton(label: 'Add a guest', onPressed: () => taps++),
                  const SizedBox(height: 2000),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(CatchMotion.fast);
    }

    await pump(saving: false);
    await tester.tap(find.text('Add a guest'));
    await pumpUi(tester);
    expect(taps, 1);

    await pump(saving: true);
    final button = tester.getCenter(find.text('Add a guest'));
    await tester.tapAt(button);
    await tester.pump(CatchMotion.fast);
    expect(taps, 1);
    await tester.dragFrom(button, const Offset(0, -200));
    await tester.pump(CatchMotion.fast);
    expect(
      tester.getCenter(find.text('Add a guest')).dy,
      lessThan(button.dy - 100),
    );

    await pump(saving: true, waits: false);
    await tester.dragFrom(const Offset(195, 400), const Offset(0, 400));
    await tester.pump(CatchMotion.fast);
    await tester.tap(find.text('Add a guest'));
    expect(taps, 2, reason: 'work beside the person holds nothing');
  });
}
