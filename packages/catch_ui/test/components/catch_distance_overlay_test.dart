import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder get _circle => find.byWidgetPredicate((widget) {
  if (widget is! DecoratedBox) return false;
  final decoration = widget.decoration;
  return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
});

void main() {
  for (final fitAvailable in [false, true]) {
    testWidgets('radius geometry: fitted=$fitAvailable', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                height: 180,
                child: Center(
                  child: CatchDistanceOverlay(fitAvailable: fitAvailable),
                ),
              ),
            ),
          ),
        ),
      );
      final diameter = fitAvailable ? 162.0 : 170.0;
      expect(tester.getSize(_circle), Size.square(diameter));
      expect(
        tester.getTopLeft(_circle),
        tester.getTopLeft(find.byType(CatchDistanceOverlay)),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
