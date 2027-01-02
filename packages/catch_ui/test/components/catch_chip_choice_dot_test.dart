import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _chip = ValueKey<String>('chip');

Future<void> _pump(
  WidgetTester tester, {
  required CatchFormat format,
  required bool selected,
}) => tester.pumpWidget(
  MaterialApp(
    home: CatchRoot(
      child: Center(
        child: CatchChip.choice(
          key: _chip,
          label: 'Quiz or trivia',
          selected: selected,
          mode: CatchChipMode.single,
          dot: format,
          colourWhenSelected: true,
          onPressed: () {},
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a chip is as tall as a tool beside it, in the same words', (
    tester,
  ) async {
    await _pump(tester, format: CatchFormat.games, selected: false);
    final face = find.descendant(
      of: find.byKey(_chip),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(face).height, CatchButtonTokens.rowHeight);
    final label = tester.widget<Text>(find.text('Quiz or trivia')).style!;
    expect((label.fontSize, label.fontWeight), (14, FontWeight.w600));
  });

  testWidgets('a chosen chip that cannot be changed keeps its look', (
    tester,
  ) async {
    Future<double> opacity({required bool selected}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            child: Center(
              child: CatchChip.selectable(
                key: _chip,
                label: 'Quiz or trivia',
                selected: selected,
                enabled: false,
                onChanged: (_) => fail('It takes no tap.'),
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.byKey(_chip)));
      await pumpUi(tester);
      return tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byKey(_chip),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
    }

    expect(await opacity(selected: true), CatchOpacity.visible);
    expect(await opacity(selected: false), CatchOpacity.disabledControl);
  });

  for (final format in CatchFormat.values) {
    testWidgets('${format.name}: a check takes the dot\'s place '
        'at the same width', (tester) async {
      await _pump(tester, format: format, selected: false);
      final resting = tester.getSize(find.byKey(_chip));
      final label = tester.getRect(find.text('Quiz or trivia')).left;
      expect(find.byIcon(CatchIcons.check), findsNothing);

      await _pump(tester, format: format, selected: true);
      expect(tester.getSize(find.byKey(_chip)), resting);
      expect(tester.getRect(find.text('Quiz or trivia')).left, label);
      final check = find.byIcon(CatchIcons.check);
      expect(check, findsOneWidget);
      expect(IconTheme.of(tester.element(check)).color, format.ink);
    });

    test('${format.name}: the check and label read on the fill', () {
      final light = format.accent.computeLuminance();
      final dark = format.ink.computeLuminance();
      final (high, low) = light > dark ? (light, dark) : (dark, light);
      expect((high + 0.05) / (low + 0.05), greaterThanOrEqualTo(4.5));
    });
  }
}
