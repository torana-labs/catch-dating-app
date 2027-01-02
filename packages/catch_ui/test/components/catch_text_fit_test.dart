import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';

// What gives way when a line is too short, measured with the real fonts: the
// test font's square letters are about twice as wide as any label.
void main() {
  setUpAll(loadCatchTestFonts);

  group('the title gives way last', () {
    Future<void> pumpAt(
      WidgetTester tester,
      CatchTopBar bar, {
      required double width,
      required double scale,
    }) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            theme: CatchThemeMode.day,
            child: CatchScreen(topBar: bar, body: const SizedBox(height: 900)),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    bool cut(WidgetTester tester, String text) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .didExceedMaxLines;

    CatchTopBar people({IconData? icon, CatchTopBarAction? action}) =>
        CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'People',
          action: action,
          button: CatchTopBarAction(
            key: const ValueKey('compose'),
            label: 'New message',
            icon: icon,
            onPressed: () {},
          ),
          actions: [
            CatchIconAction.toolbar(
              icon: CatchIcons.more,
              tooltip: 'More',
              onPressed: () {},
            ),
          ],
        );
    final compose = find.byKey(const ValueKey('compose'));

    testWidgets('a label that fits is drawn without its glyph', (tester) async {
      await pumpAt(tester, people(icon: CatchIcons.add), width: 390, scale: 1);
      expect(find.text('New message'), findsOneWidget);
      expect(find.byIcon(CatchIcons.add), findsNothing);
      expect(cut(tester, 'People'), isFalse);
    });

    testWidgets('a label with a glyph falls back to it', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAt(tester, people(icon: CatchIcons.add), width: 320, scale: 2);
      expect(find.text('New message'), findsNothing);
      expect(tester.widget<CatchIconAction>(compose).tooltip, 'New message');
      expect(find.bySemanticsLabel('New message'), findsOneWidget);
      expect(
        tester.getSize(compose),
        Size.square(CatchPlatformTokens.minimumInteractiveExtent),
      );
      expect(cut(tester, 'People'), isFalse);
      semantics.dispose();
    });

    testWidgets('a label without one takes two lines at most, ending on the '
        'content edge', (tester) async {
      await pumpAt(
        tester,
        CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Guests',
          button: CatchTopBarAction(label: 'Save changes', onPressed: () {}),
        ),
        width: 320,
        scale: 2,
      );
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Save changes'),
          matching: find.byType(RichText),
        ),
      );
      expect(
        label
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 12),
            )
            .map((box) => box.top)
            .toSet(),
        hasLength(2),
      );
      expect(
        tester.getRect(find.byType(CatchButton)).right,
        moreOrLessEquals(
          320 - GeneratedCatchLayoutTokens.gutterCompact,
          epsilon: 1,
        ),
      );
      expect(cut(tester, 'Guests'), isFalse);
    });

    testWidgets('a quieter label stays while the main one falls back', (
      tester,
    ) async {
      await pumpAt(
        tester,
        people(
          icon: CatchIcons.add,
          action: CatchTopBarAction(label: 'Edit', onPressed: () {}),
        ),
        width: 390,
        scale: 1.5,
      );
      expect(find.text('Edit'), findsOneWidget);
      expect(tester.widget(compose), isA<CatchIconAction>());
      expect(cut(tester, 'People'), isFalse);
    });

    testWidgets('a live badge is measured too', (tester) async {
      await pumpAt(
        tester,
        CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: 'Check-in',
          live: 'Live · 7:40 AM',
          button: CatchTopBarAction(label: 'End', onPressed: () {}),
        ),
        width: 390,
        scale: 1,
      );
      final measured = CatchBadge.liveWidthOf(
        tester.element(find.byType(CatchBadge)),
        'Live · 7:40 AM',
      );
      expect(
        tester.getSize(find.byType(CatchBadge)).width,
        moreOrLessEquals(measured, epsilon: 1.5),
      );
    });
  });

  testWidgets('a badge sits beside the title, and under it before it cuts it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (width, beside) in [(600.0, true), (320.0, false)]) {
      tester.view.physicalSize = Size(width, 844);
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: CatchRoot(
              theme: CatchThemeMode.day,
              child: CatchIndexRow(
                title: 'Tuesday Trivia Night',
                subtitle: 'Can I bring my sister?',
                badge: const CatchIndexRowBadge(label: 'Guests and waitlist'),
                onTap: () {},
                end: const CatchRowEnd.value('7:12 PM'),
              ),
            ),
          ),
        ),
      );
      final title = tester.getRect(find.text('Tuesday Trivia Night'));
      final badge = tester.getRect(find.byType(CatchBadge));
      if (beside) {
        expect(badge.left - title.right, CatchSpacing.s2);
        expect(badge.center.dy, moreOrLessEquals(title.center.dy, epsilon: 1));
      } else {
        expect(badge.top, greaterThanOrEqualTo(title.bottom));
      }
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('Tuesday Trivia Night'),
          matching: find.byType(RichText),
        ),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    }
  });
}
