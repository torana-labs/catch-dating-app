import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a floating button is a pill with a shadow and no outline', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Center(
            child: CatchButton.floating(
              icon: CatchIcons.list,
              label: 'List',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );

    final face = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(CatchButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = face.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(CatchRadius.pill));
    expect(decoration.boxShadow, CatchElevation.iconButtonFloat);
    expect(face.foregroundDecoration, isNull);
  });
}
