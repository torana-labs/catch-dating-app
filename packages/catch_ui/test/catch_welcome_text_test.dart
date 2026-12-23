import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders supplied copy with a painted, spoken full stop', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const CatchWelcomeText(
        text: 'le soleil',
        color: Colors.black,
        periodColor: Colors.orange,
      ),
    );
    final text = tester.widget<Text>(find.byKey(CatchWelcomeText.textKey));
    final span = text.textSpan! as TextSpan;
    expect(span.toPlainText(), 'le soleil.');
    expect((span.children!.last as TextSpan).style!.color, Colors.orange);
    expect(find.bySemanticsLabel('le soleil.'), findsOneWidget);
    expect(text.maxLines, 1);
    expect(text.textAlign, TextAlign.center);
    expect(
      text.style!.fontVariations,
      contains(const FontVariation('wdth', CatchFonts.archivoWidth)),
    );
    expect(text.style!.fontSize, CatchWelcomeTokens.welcomeLineFontSize);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('without a period colour the line sets no full stop', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchWelcomeText(text: 'Get', color: Colors.black),
    );
    final text = tester.widget<Text>(find.byKey(CatchWelcomeText.textKey));
    expect(text.textSpan!.toPlainText(), 'Get');
  });

  testWidgets('occupies one reel row and pins the baseline in it', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchWelcomeText(text: 'Get', color: Colors.black),
    );
    expect(
      tester.getSize(find.byType(CatchWelcomeText)).height,
      CatchWelcomeTokens.welcomeReelRowHeight,
    );
    final baseline = tester.widget<Baseline>(find.byType(Baseline));
    expect(baseline.baseline, CatchWelcomeTokens.welcomeLineBaselineInRow);
  });

  testWidgets('caps large text scale', (tester) async {
    await _pump(
      tester,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(2)),
        child: CatchWelcomeText(
          text: 'stretching',
          color: Colors.black,
          periodColor: Colors.black,
        ),
      ),
    );
    final text = tester.widget<Text>(find.byKey(CatchWelcomeText.textKey));
    expect(
      text.textScaler!.scale(1),
      CatchWelcomeTokens.welcomeReelMaxTextScale,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Center(child: SizedBox(width: 360, child: child)),
  ),
);
