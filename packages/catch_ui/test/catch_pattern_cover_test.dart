import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _colors = CatchPatternCoverColors(
  start: Color(0xFFF3E6D8),
  end: Color(0xFFD9B79A),
  line: Color(0x99B4532A),
  block: Color(0x33B4532A),
  accent: Color(0xFFB4532A),
);

void main() {
  testWidgets('the cover fills its space, clips to it and centers its child', (
    tester,
  ) async {
    const mark = ValueKey('mark');
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: const Center(
          child: SizedBox(
            width: 300,
            height: 200,
            child: CatchPatternCover(
              colors: _colors,
              child: SizedBox(key: mark, width: 40, height: 40),
            ),
          ),
        ),
      ),
    );

    final cover = find.byType(CatchPatternCover);
    expect(tester.getSize(cover), const Size(300, 200));
    expect(tester.getCenter(find.byKey(mark)), tester.getCenter(cover));
    final clip = find.descendant(of: cover, matching: find.byType(ClipRect));
    expect(clip, findsOneWidget);
    expect(tester.getRect(clip.first), tester.getRect(cover));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cover without a child draws its pattern alone', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.dark,
        home: const Center(
          child: SizedBox.square(
            dimension: 72,
            child: CatchPatternCover(colors: _colors),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(CatchPatternCover)), const Size(72, 72));
    expect(tester.takeException(), isNull);
  });

  test('cover colours compare by value', () {
    final same = CatchPatternCoverColors(
      start: _colors.start,
      end: _colors.end,
      line: _colors.line,
      block: _colors.block,
      accent: _colors.accent,
    );
    final other = CatchPatternCoverColors(
      start: _colors.start,
      end: _colors.end,
      line: _colors.line,
      block: _colors.block,
      accent: CatchTokens.editorialBlack,
    );

    expect(same, _colors);
    expect(same.hashCode, _colors.hashCode);
    expect(other, isNot(_colors));
  });
}
