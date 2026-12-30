import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _chip = ValueKey<String>('chip');

Future<void> _pump(
  WidgetTester tester, {
  required CatchFormat format,
  required bool selected,
  CatchChipSize size = CatchChipSize.md,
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
          size: size,
          onPressed: () {},
        ),
      ),
    ),
  ),
);

void main() {
  for (final format in CatchFormat.values) {
    for (final size in CatchChipSize.values) {
      testWidgets('${format.name} ${size.name}: a check takes the dot\'s place '
          'at the same width', (tester) async {
        await _pump(tester, format: format, selected: false, size: size);
        final resting = tester.getSize(find.byKey(_chip));
        final label = tester.getRect(find.text('Quiz or trivia')).left;
        expect(find.byIcon(CatchIcons.check), findsNothing);

        await _pump(tester, format: format, selected: true, size: size);
        expect(tester.getSize(find.byKey(_chip)), resting);
        expect(tester.getRect(find.text('Quiz or trivia')).left, label);
        final check = find.byIcon(CatchIcons.check);
        expect(check, findsOneWidget);
        expect(IconTheme.of(tester.element(check)).color, format.ink);
      });
    }

    test('${format.name}: the check and label read on the fill', () {
      final light = format.accent.computeLuminance();
      final dark = format.ink.computeLuminance();
      final (high, low) = light > dark ? (light, dark) : (dark, light);
      expect((high + 0.05) / (low + 0.05), greaterThanOrEqualTo(4.5));
    });
  }
}
