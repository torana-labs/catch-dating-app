import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

/// Each box's fill, in the order of the nesting.
List<Color?> _boxes(WidgetTester tester) => [
  for (final surface in find.byType(CatchSurface).evaluate())
    (tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byElementPredicate((e) => e == surface),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .firstWhere((box) => box.color != null))
        .color,
];

void main() {
  for (final theme in CatchThemeMode.values) {
    for (final depth in [1, 2, 3]) {
      testWidgets('a small button shows on box $depth, ${theme.name}', (
        tester,
      ) async {
        Widget child = CatchButton.row(label: 'Help', onPressed: () {});
        for (var i = 0; i < depth; i++) {
          child = CatchSurface(child: child);
        }
        await tester.pumpWidget(
          MaterialApp(
            theme: theme == CatchThemeMode.night
                ? CatchTheme.dark
                : CatchTheme.light,
            home: CatchRoot(theme: theme, child: child),
          ),
        );
        await pumpUi(tester);
        final face =
            tester
                    .widget<DecoratedBox>(
                      find.byKey(const ValueKey('catch_button.face')),
                    )
                    .decoration
                as BoxDecoration;
        expect(face.color, isNotNull);
        expect(face.color, isNot(_boxes(tester).last));
      });
    }
  }
}
