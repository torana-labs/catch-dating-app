import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget scene) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Center(child: SizedBox(width: 300, height: 400, child: scene)),
  ),
);

void main() {
  testWidgets('the scene lays marks out for its own size', (tester) async {
    final sizes = <Size>[];
    await _pump(
      tester,
      CatchCelebrationOverlay(
        marksBuilder: (size) {
          sizes.add(size);
          return [
            CatchCelebrationMark.dot(
              center: size.center(Offset.zero),
              extent: 6,
              color: CatchTokens.editorialBlack,
            ),
            CatchCelebrationMark.spoke(
              origin: size.center(Offset.zero),
              angle: 0.5,
              length: 80,
              width: 2,
              color: CatchTokens.editorialBlack,
            ),
          ];
        },
      ),
    );

    expect(sizes, isNotEmpty);
    expect(sizes.last, const Size(300, 400));
  });

  testWidgets('the scene takes no input and keeps its label', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
            Positioned.fill(
              child: CatchCelebrationOverlay(
                semanticLabel: 'Shared reveal',
                vignette: 0.5,
                flash: 1,
                marksBuilder: (_) => const [],
              ),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.byType(CatchCelebrationOverlay));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Shared reveal'), findsOneWidget);
  });

  testWidgets('a zero vignette and flash draw neither layer', (tester) async {
    await _pump(tester, CatchCelebrationOverlay(marksBuilder: (_) => const []));

    expect(find.byType(ShaderMask), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CatchCelebrationOverlay),
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );
  });

  test('marks compare by value', () {
    const a = CatchCelebrationMark.dot(
      center: Offset(1, 2),
      extent: 3,
      color: CatchTokens.editorialWhite,
    );
    const b = CatchCelebrationMark.dot(
      center: Offset(1, 2),
      extent: 3,
      color: CatchTokens.editorialWhite,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}
