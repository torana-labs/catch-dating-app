import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final progress in [0.0, 1.0]) {
    testWidgets(
      'fade-scale endpoint $progress preserves the route transition',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: CatchRevealViewport(
              animation: AlwaysStoppedAnimation(progress),
              child: const Text('Route content'),
            ),
          ),
        );
        final viewport = find.byType(CatchRevealViewport);
        final fade = tester.widget<FadeTransition>(
          find.descendant(of: viewport, matching: find.byType(FadeTransition)),
        );
        final scale = tester.widget<ScaleTransition>(
          find.descendant(of: viewport, matching: find.byType(ScaleTransition)),
        );
        expect(fade.opacity.value, progress);
        expect(scale.scale.value, progress == 0 ? 0.985 : 1);
      },
    );
  }
}
