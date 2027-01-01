import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('an icon tile is a filled square with small corners and no '
      'outline', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Center(
          child: CatchIconTile(
            icon: CatchIcons.location,
            iconColor: CatchTokens.light.ink,
          ),
        ),
      ),
    );

    final look =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(CatchIconTile),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(look.border, isNull);
    expect(look.borderRadius, BorderRadius.circular(CatchRadius.sm));
    expect(look.color, CatchTokens.light.tile);
  });
}
