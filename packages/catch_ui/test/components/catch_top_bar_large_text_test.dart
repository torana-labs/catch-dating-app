import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';
import '../support/pump_helpers.dart';

const _title = 'WhatsApp permissions';

Future<void> _pump(
  WidgetTester tester, {
  required double textScale,
  required CatchTopBarVariant variant,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
        ),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchScreen(
            topBar: CatchTopBar(
              variant: variant,
              title: _title,
              back: const CatchTopBarBack(),
            ),
            body: const SizedBox(key: ValueKey('body'), height: 2000),
          ),
        ),
      ),
    ),
  );
  await pumpUi(tester);
}

RenderParagraph _titleParagraph(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(
      find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.byType(RichText),
      ),
    )
    .firstWhere((paragraph) => paragraph.text.toPlainText() == _title);

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a title stays on one line at the default text size', (
    tester,
  ) async {
    await _pump(tester, textScale: 1, variant: CatchTopBarVariant.tool);

    final paragraph = _titleParagraph(tester);
    expect(paragraph.maxLines, 1);
    expect(tester.takeException(), isNull);
  });

  for (final variant in [CatchTopBarVariant.tool, CatchTopBarVariant.subject]) {
    testWidgets('a ${variant.name} title wraps at 200% and the bar grows', (
      tester,
    ) async {
      await _pump(tester, textScale: 1, variant: variant);
      final oneLineHeight = tester.getSize(find.byType(CatchTopBar)).height;

      await _pump(tester, textScale: 2, variant: variant);
      final paragraph = _titleParagraph(tester);
      expect(paragraph.maxLines, 2);
      expect(paragraph.didExceedMaxLines, isFalse);

      final bar = tester.getRect(find.byType(CatchTopBar));
      final title = tester.getRect(find.text(_title));
      expect(bar.height, greaterThan(oneLineHeight));
      expect(title.top, greaterThanOrEqualTo(bar.top));
      expect(title.bottom, lessThanOrEqualTo(bar.bottom));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a live title keeps one line beside its badge at 200%', (
    tester,
  ) async {
    await _pump(tester, textScale: 2, variant: CatchTopBarVariant.live);

    expect(_titleParagraph(tester).maxLines, 1);
    expect(tester.takeException(), isNull);
  });
}
