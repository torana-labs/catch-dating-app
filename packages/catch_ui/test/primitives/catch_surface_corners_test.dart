import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget tile(String id) => CatchSurface(
    key: ValueKey(id),
    child: const SizedBox(height: 10, width: 10),
  );

  // The outer corner, and how far the content starts inside it.
  (double, double) look(WidgetTester tester, String id) {
    final surface = find.byKey(ValueKey(id));
    final box = find.descendant(
      of: surface,
      matching: find.byType(DecoratedBox),
    );
    final decoration =
        tester.widget<DecoratedBox>(box.first).decoration as BoxDecoration;
    final content = find.descendant(
      of: surface,
      matching: find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 10,
      ),
    );
    return (
      (decoration.borderRadius! as BorderRadius).topLeft.x,
      tester.getTopLeft(content).dy - tester.getTopLeft(surface).dy,
    );
  }

  for (final theme in CatchThemeMode.values) {
    testWidgets('a tile has small corners inside any box, by ${theme.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            theme: theme,
            child: Column(
              children: [
                tile('page'),
                CatchSurface(child: tile('tile')),
                CatchSurface(
                  block: CatchSurfaceBlock.spotlight,
                  child: tile('ink'),
                ),
                CatchSurface(
                  block: CatchSurfaceBlock.spotlight,
                  color: CatchSurfaceColor.run,
                  child: tile('colour'),
                ),
                CatchSurface(
                  block: CatchSurfaceBlock.floating,
                  child: Column(
                    children: [
                      tile('floating'),
                      CatchSurface(child: tile('in floating')),
                    ],
                  ),
                ),
                CatchSurface(
                  child: CatchSurface(
                    block: CatchSurfaceBlock.floating,
                    child: tile('popover'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // A floating block is a page of its own.
      for (final id in ['page', 'floating', 'popover']) {
        expect(look(tester, id), (20, 16), reason: id);
      }
      for (final id in ['tile', 'ink', 'colour', 'in floating']) {
        expect(look(tester, id), (16, 12), reason: id);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
