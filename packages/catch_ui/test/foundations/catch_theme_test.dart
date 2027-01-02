import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, theme, t) in [
    ('day', CatchTheme.light, CatchTokens.light),
    ('night', CatchTheme.dark, CatchTokens.dark),
  ]) {
    test('Material shows no color of its own by $name', () {
      final ours = {
        t.ground,
        t.tile,
        t.nested,
        t.track,
        t.ink,
        t.ink2,
        t.primary,
        t.onPrimary,
        t.controlLine,
        t.line,
        t.scrim,
        t.danger,
        t.tintCoral,
        t.deepCoral,
        // A shadow is black, and no surface takes a tint when it floats.
        Colors.black,
        Colors.transparent,
      };
      final properties = DiagnosticPropertiesBuilder();
      theme.colorScheme.debugFillProperties(properties);
      final colors = {
        for (final property in properties.properties)
          if (property case ColorProperty(:final name?, :final value?))
            name: value,
      };
      expect(colors, hasLength(greaterThan(40)));
      expect({
        for (final MapEntry(key: role, value: color) in colors.entries)
          if (!ours.contains(color)) role: color,
      }, isEmpty);
    });

    testWidgets('a question on iPhone draws its buttons in our ink by $name', (
      tester,
    ) async {
      late Color primary;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              primary = CupertinoTheme.of(context).primaryColor;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(primary, t.primary);
    });
  }
}
