import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'legacy full-band declarations still require a proven paint extent',
    (tester) async {
      const key = ValueKey('unowned-full-band');
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.dark,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: CatchFieldGeometryScope(
                gutterOwnership: CatchFieldGeometryScopeMode.container,
                interactionShape: CatchFieldGeometryScopeVariant.fullBleedBand,
                child: CatchFieldSurface(
                  pressedOverlayKey: key,
                  states: {WidgetState.hovered},
                  child: SizedBox(height: 60, width: double.infinity),
                ),
              ),
            ),
          ),
        ),
      );
      final paint = tester.widget<AnimatedContainer>(find.byKey(key));
      final decoration = paint.decoration! as BoxDecoration;
      expect(decoration.borderRadius, isNotNull);
      expect(decoration.borderRadius, isNot(BorderRadius.zero));
      expect(tester.takeException(), isNull);
    },
  );
}
