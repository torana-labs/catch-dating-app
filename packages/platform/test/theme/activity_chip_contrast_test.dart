import 'dart:math' as math;

import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/activity_style_samples.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'activity-colored chip text contrast clears 4.5:1, dark=$dark',
      (tester) async {
        final palette = dark ? ActivityPalette.dark : ActivityPalette.light;
        final cases = [for (final kind in ActivityPalette.activityOrder) kind];
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: Scaffold(
              body: Wrap(
                children: [
                  for (final kind in cases)
                    CatchChip.choice(
                      key: ValueKey(kind),
                      label: palette.getActivity(kind).label,
                      selected: true,
                      mode: CatchChipMode.multiple,
                      accent: palette.getActivity(kind).deep,
                      onPressed: () {},
                    ),
                ],
              ),
            ),
          ),
        );
        for (final kind in cases) {
          final chip = find.byKey(ValueKey(kind));
          final label = tester.widget<Text>(
            find.descendant(of: chip, matching: find.byType(Text)),
          );
          final surface = tester.widget<AnimatedContainer>(
            find.descendant(of: chip, matching: find.byType(AnimatedContainer)),
          );
          final fill = (surface.decoration! as BoxDecoration).color!;
          final foreground = label.style!.color!;
          expect(
            _contrast(foreground, fill),
            greaterThanOrEqualTo(4.5),
            reason: '${kind.name}/dark=$dark',
          );
          expect(fill, palette.getActivity(kind).deep);
          expect(foreground, CatchTokens.editorialWhite);
        }
      },
    );
  }
}
