import 'dart:ui' show Tristate;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _longTitle = 'Tuesday delivery review';

Future<void> _pump(
  WidgetTester tester,
  Widget row, {
  double width = 390,
  double textScale = 1,
  CatchThemeMode theme = CatchThemeMode.day,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: CatchRoot(
          theme: theme,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: row),
          ),
        ),
      ),
    ),
  ),
);

CatchIndexRow _row(
  CatchRowEnd end, {
  VoidCallback? onTap,
  String title = 'Tuesday run',
}) => CatchIndexRow(
  title: title,
  density: CatchIndexRowSize.compact,
  onTap: onTap,
  end: end,
);

final _chevron = find.byIcon(CatchIcons.disclosure);

bool _rowIsLit(WidgetTester tester) =>
    (tester
                .widget<DecoratedBox>(
                  find.byKey(CatchRowPressSurface.overlayKey),
                )
                .decoration
            as BoxDecoration)
        .color!
        .a >
    0;

void main() {
  testWidgets('a row action being done keeps its place and takes no taps', (
    tester,
  ) async {
    var removed = 0;
    var opened = 0;
    Future<Rect> show({required bool busy}) async {
      await _pump(
        tester,
        _row(
          CatchRowEnd.action(
            label: 'Remove',
            busy: busy,
            onPressed: () => removed++,
          ),
          onTap: () => opened++,
        ),
      );
      return tester.getRect(find.byType(CatchButton));
    }

    final resting = await show(busy: false);
    expect(await show(busy: true), resting);
    expect(
      tester.widget<CatchButton>(find.byType(CatchButton)).status,
      CatchButtonStatus.loading,
    );
    await tester.tap(find.byType(CatchButton));
    expect((removed, opened), (0, 0));
    await tester.tap(find.text('Tuesday run'));
    expect(opened, 1);
  });

  testWidgets('a chevron shows exactly when the row opens and has no action '
      'or control', (tester) async {
    void open() {}
    final cases = <(CatchRowEnd, VoidCallback?, bool)>[
      (const CatchRowEnd.none(), null, false),
      (const CatchRowEnd.opens(), open, true),
      (const CatchRowEnd.value('12'), null, false),
      (const CatchRowEnd.value('12'), open, true),
      (const CatchRowEnd.value(null), open, true),
      (
        const CatchRowEnd.valueBadge(CatchIndexRowBadge(label: 'Live')),
        open,
        true,
      ),
      (CatchRowEnd.action(label: 'Check in', onPressed: open), open, false),
      (
        CatchRowEnd.control(CatchToggleInput(value: true, onChanged: (_) {})),
        open,
        false,
      ),
    ];
    for (final (end, onTap, shown) in cases) {
      await _pump(tester, _row(end, onTap: onTap));
      expect(
        _chevron,
        shown ? findsOneWidget : findsNothing,
        reason: '${end.runtimeType}, tappable: ${onTap != null}',
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a value draws its text, its second line and its badge', (
    tester,
  ) async {
    await _pump(tester, _row(const CatchRowEnd.value('9:41', detail: '28')));
    expect(find.text('9:41'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    await _pump(
      tester,
      _row(const CatchRowEnd.valueBadge(CatchIndexRowBadge(label: 'Live'))),
    );
    expect(find.widgetWithText(CatchBadge, 'Live'), findsOneWidget);
  });

  testWidgets('an action is a 36 px chip with a full tap target', (
    tester,
  ) async {
    await _pump(
      tester,
      _row(CatchRowEnd.action(label: 'Let in', onPressed: () {})),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('catch_button.face'))).height,
      CatchButtonTokens.rowHeight,
    );
    final target = tester.getSize(find.byType(CatchButton));
    expect(target.height, greaterThanOrEqualTo(44));
    expect(target.width, greaterThanOrEqualTo(44));
  });

  testWidgets('a row is answered with small buttons, and the answer given is '
      'ink', (tester) async {
    final pressed = <String>[];
    var opened = 0;
    await _pump(
      tester,
      _row(
        CatchRowEnd.answer(
          options: const [
            CatchOption(
              value: 'Came',
              label: 'Came',
              semanticLabel: 'Leela: Came',
            ),
            CatchOption(
              value: "Didn't",
              label: "Didn't",
              semanticLabel: "Leela: Didn't",
            ),
          ],
          value: 'Came',
          onChanged: pressed.add,
          optionKeyBuilder: ValueKey<String>.new,
        ),
        onTap: () => opened++,
      ),
    );
    Color fill(String label) =>
        (tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: find.byKey(ValueKey<String>(label)),
                        matching: find.byKey(
                          const ValueKey('catch_button.face'),
                        ),
                      ),
                    )
                    .decoration
                as BoxDecoration)
            .color!;
    expect(fill('Came'), CatchTokens.light.primary);
    expect(fill("Didn't"), isNot(CatchTokens.light.primary));
    expect(_chevron, findsNothing);
    final semantics = tester.ensureSemantics();
    for (final (label, chosen) in const [('Came', true), ("Didn't", false)]) {
      final node = tester.getSemantics(find.text(label));
      expect(node.label, startsWith('Leela: $label'));
      expect(
        node.flagsCollection.isSelected,
        chosen ? Tristate.isTrue : Tristate.isFalse,
      );
      expect(node.flagsCollection.isButton, isTrue);
    }
    semantics.dispose();
    await tester.tap(find.text("Didn't"));
    expect(pressed, ["Didn't"]);
    expect(opened, 0, reason: 'an answer does not open the row');
    final target = tester.getSize(find.byKey(const ValueKey<String>('Came')));
    expect(target.height, greaterThanOrEqualTo(44));
  });

  testWidgets('the chip stands out from its box on day and night', (
    tester,
  ) async {
    for (final theme in [CatchThemeMode.day, CatchThemeMode.night]) {
      await _pump(
        tester,
        _row(CatchRowEnd.action(label: 'Let in', onPressed: () {})),
        theme: theme,
      );
      final face = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('catch_button.face')),
      );
      final tokens = CatchTokens.of(tester.element(find.byType(CatchButton)));
      final fill = (face.decoration as BoxDecoration).color!;
      expect(fill, isNot(tokens.tile));
      expect(fill, tokens.nested);
    }
  });

  testWidgets('the row and its chip answer their own presses', (tester) async {
    var opened = 0;
    var acted = 0;
    await _pump(
      tester,
      _row(
        CatchRowEnd.action(label: 'Let in', onPressed: () => acted += 1),
        onTap: () => opened += 1,
      ),
    );
    await tester.tap(find.text('Let in'));
    expect((opened, acted), (0, 1));
    await tester.tap(find.text('Tuesday run'));
    expect((opened, acted), (1, 1));

    final onChip = await tester.startGesture(
      tester.getCenter(find.text('Let in')),
    );
    await tester.pump(kPressTimeout);
    expect(_rowIsLit(tester), isFalse);
    await onChip.up();
    final onRow = await tester.startGesture(
      tester.getCenter(find.text('Tuesday run')),
    );
    await tester.pump(kPressTimeout);
    expect(_rowIsLit(tester), isTrue);
    await onRow.up();
  });

  testWidgets('a disabled chip does not open the row', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      _row(
        const CatchRowEnd.action(label: 'Let in', onPressed: null),
        onTap: () => opened += 1,
      ),
    );
    await tester.tap(find.text('Let in'));
    expect(opened, 0);
  });

  testWidgets('pressing the end of a row that opens presses the row', (
    tester,
  ) async {
    var opened = 0;
    await _pump(
      tester,
      _row(const CatchRowEnd.value('12'), onTap: () => opened += 1),
    );
    await tester.tap(_chevron);
    await tester.tap(find.text('12'));
    expect(opened, 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a control is reachable by a screen reader beside its row', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var on = false;
    await _pump(
      tester,
      _row(
        CatchRowEnd.control(
          CatchToggleInput(
            value: false,
            semanticLabel: 'Pause bookings',
            onChanged: (value) => on = value,
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Pause bookings'), findsOneWidget);
    expect(find.bySemanticsLabel('Tuesday run'), findsOneWidget);
    await tester.tap(find.byType(CatchToggleInput));
    expect(on, isTrue);
    handle.dispose();
  });

  for (final (width, textScale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 1.0)]) {
    testWidgets('a long title wraps beside or above its chip at $width px and '
        '$textScale text', (tester) async {
      await _pump(
        tester,
        _row(
          CatchRowEnd.action(label: 'Check in now', onPressed: () {}),
          title: _longTitle,
        ),
        width: width,
        textScale: textScale,
      );
      expect(tester.takeException(), isNull);
      final title = tester.renderObject<RenderParagraph>(find.text(_longTitle));
      expect(title.didExceedMaxLines, isFalse);
      final row = tester.getRect(find.byType(CatchIndexRow));
      final chip = tester.getRect(find.byType(CatchButton));
      expect(chip.right, lessThanOrEqualTo(row.right));
      expect(chip.overlaps(tester.getRect(find.text(_longTitle))), isFalse);
    });
  }

  testWidgets('an end wider than half the row drops under a long title', (
    tester,
  ) async {
    await _pump(
      tester,
      _row(
        CatchRowEnd.action(label: 'Check in now', onPressed: () {}),
        title: _longTitle,
      ),
      width: 320,
      textScale: 2,
    );
    expect(
      tester.getTopLeft(find.byType(CatchButton)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text(_longTitle)).dy),
    );
  });

  testWidgets('at large text a value drops before it breaks a word', (
    tester,
  ) async {
    for (final width in [320.0, 400.0]) {
      await _pump(
        tester,
        _row(
          const CatchRowEnd.value('Connected'),
          onTap: () {},
          title: 'Memberships',
        ),
        width: width,
        textScale: 2,
      );
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Memberships'),
          matching: find.byType(RichText),
        ),
      );
      // At 320 this word is wider than the whole row, so only 400 can hold it.
      if (width == 400.0) {
        expect(
          title.size.width,
          greaterThanOrEqualTo(title.getMinIntrinsicWidth(double.infinity)),
          reason: 'the title is split inside a word',
        );
      }
      expect(
        tester.getTopLeft(find.text('Connected')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('Memberships')).dy),
      );
    }
  });

  testWidgets('at large text a switch drops before it breaks a word', (
    tester,
  ) async {
    Future<(Rect, Rect)> rects(String title, double textScale) async {
      await _pump(
        tester,
        CatchSettingRow(
          title: title,
          value: true,
          onChanged: (_) {},
          contractExemption: 'Test.',
        ),
        textScale: textScale,
      );
      return (
        tester.getRect(find.text(title)),
        tester.getRect(find.byType(CatchToggleInput)),
      );
    }

    final (words, toggle) = await rects('Show newsletter', 2);
    expect(toggle.top, greaterThanOrEqualTo(words.bottom));
    expect(toggle.left, words.left);

    // Shorter words, or ordinary text, leave it beside them.
    for (final (title, scale) in [
      ('Show it all', 2.0),
      ('Show newsletter', 1.0),
    ]) {
      final (beside, end) = await rects(title, scale);
      expect(end.left, greaterThan(beside.right), reason: title);
    }
  });

  for (final (name, end) in [
    ('opens', const CatchRowEnd.opens()),
    ('shows a value', const CatchRowEnd.value('4 guests')),
  ]) {
    testWidgets('a footer keeps the whole width of a row that $name', (
      tester,
    ) async {
      const footer = Key('footer');
      await _pump(
        tester,
        CatchIndexRow(
          title: 'Rhea Kapoor',
          density: CatchIndexRowSize.compact,
          onTap: () {},
          end: end,
          footer: const SizedBox(key: footer, height: 24),
        ),
      );
      final row = tester.getRect(find.byType(CatchIndexRow));
      final footerRect = tester.getRect(find.byKey(footer));
      // The row's own box keeps a margin on each side.
      expect(footerRect.width, row.width - CatchSpacing.s4 * 2);
      expect(
        tester.getRect(_chevron).bottom,
        lessThanOrEqualTo(footerRect.top),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  test('a label over twelve characters is refused', () {
    expect(
      () => CatchRowEnd.action(label: 'Check in nows', onPressed: () {}),
      throwsAssertionError,
    );
    expect(
      CatchRowEnd.action(label: 'Check in now', onPressed: () {}),
      isA<CatchRowEndAction>(),
    );
  });

  test('a control is one of the kit controls', () {
    expect(
      () => CatchRowEnd.control(CatchButton(label: 'Open', onPressed: () {})),
      throwsAssertionError,
    );
  });

  testWidgets('a row that opens may not end in nothing', (tester) async {
    await _pump(tester, _row(const CatchRowEnd.none(), onTap: () {}));
    expect(tester.takeException(), isAssertionError);
  });
}
