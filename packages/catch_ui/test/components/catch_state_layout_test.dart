import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An empty and a failed page are laid out alike; the icon's color tells them
/// apart.
void main() {
  const title = 'Your payments';
  const message = 'One sentence that says what to do about it.';

  Future<(List<(Offset, double)>, Color?)> layOut(
    WidgetTester tester,
    Widget state, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Material(
            child: SingleChildScrollView(child: Center(child: state)),
          ),
        ),
      ),
    );
    final icon = tester.widget<Icon>(find.byIcon(CatchIcons.receipt));
    final top = tester.getTopLeft(find.byIcon(CatchIcons.receipt)).dy;
    return (
      [
        for (final finder in [
          find.byIcon(CatchIcons.receipt),
          find.text(title),
          find.text(message),
          find.byType(CatchButton),
        ])
          // Its middle and its height: the margins beside a sentence differ.
          (
            tester.getCenter(finder).translate(0, -top),
            tester.getSize(finder).height,
          ),
      ],
      icon.color,
    );
  }

  Widget empty() => CatchEmptyState(
    icon: CatchIcons.receipt,
    title: title,
    message: message,
    actions: [CatchButton(label: 'Go', onPressed: () {})],
  );
  Widget failed() => CatchErrorState(
    icon: CatchIcons.receipt,
    title: title,
    message: message,
    mode: CatchErrorStateMode.inline,
    actions: [CatchButton(label: 'Go', onPressed: () {})],
  );

  testWidgets('every part stands in the same place in both', (tester) async {
    final (emptyParts, emptyColor) = await layOut(tester, empty());
    final (failedParts, failedColor) = await layOut(tester, failed());
    expect(failedParts, emptyParts);
    expect(failedColor, isNot(emptyColor));
    expect(emptyParts.last.$2, 48);
    for (final part in emptyParts) {
      expect(part.$1.dx, closeTo(195, 1));
    }
  });

  testWidgets('double text still fits', (tester) async {
    await layOut(tester, empty(), textScale: 2);
    expect(tester.takeException(), isNull);
    await layOut(tester, failed(), textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
