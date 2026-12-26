import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (overMap, fill, ground) in [
    (false, CatchTokens.dark.tile, CatchGround.nightTile),
    (true, CatchTokens.dark.ground, CatchGround.night),
  ]) {
    testWidgets('a floating sheet at night: overMap=$overMap', (tester) async {
      const body = Key('body');
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.dark,
          home: CatchRoot(
            theme: CatchThemeMode.night,
            child: CatchSheet.contained(
              scrim: false,
              overMap: overMap,
              child: const SizedBox(key: body, height: 40),
            ),
          ),
        ),
      );

      final panel = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(CatchSheet),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((panel.decoration as BoxDecoration).color, fill);
      expect(CatchRootScope.groundOf(tester.element(find.byKey(body))), ground);
    });
  }
}
