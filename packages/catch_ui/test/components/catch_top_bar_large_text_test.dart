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
  CatchTopBar? bar,
  Size size = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchScreen(
            topBar:
                bar ??
                CatchTopBar(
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

  testWidgets('a title that fits keeps one line at the default text size', (
    tester,
  ) async {
    await _pump(tester, textScale: 1, variant: CatchTopBarVariant.tool);

    final paragraph = _titleParagraph(tester);
    expect(paragraph.size.height, lessThan(30));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'beside a live time and a label the title takes the second line',
    (tester) async {
      await _pump(
        tester,
        textScale: 1,
        variant: CatchTopBarVariant.live,
        bar: const CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: 'Pickleball Ladder',
          back: CatchTopBarBack(),
          live: 'Live · 7:38 AM',
          action: CatchTopBarAction(label: 'Set up'),
        ),
      );
      RenderParagraph lines(String text) => tester.renderObject(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(lines('Set up').size.height, lessThan(24));
      expect(lines('Pickleball Ladder').size.height, greaterThan(30));
      expect(lines('Pickleball Ladder').didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a title too long for two lines moves under the actions', (
    tester,
  ) async {
    const title = 'Tuesday Evening Singles Table Mixer';
    await _pump(
      tester,
      textScale: 1,
      variant: CatchTopBarVariant.live,
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.live,
        title: title,
        back: CatchTopBarBack(),
        live: 'Live · 7:38 AM',
        action: CatchTopBarAction(label: 'Set up'),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(title), matching: find.byType(RichText)),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      tester.getTopLeft(find.text(title)).dy,
      greaterThan(tester.getBottomLeft(find.text('Set up')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fact under the title is not cut to fold the title', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 1,
      variant: CatchTopBarVariant.live,
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.live,
        title: 'Pickleball Ladder',
        status: '10 players · 4 courts',
        back: CatchTopBarBack(),
        live: 'Live · 7:38 AM',
        action: CatchTopBarAction(label: 'Set up'),
      ),
    );
    for (final text in ['Pickleball Ladder', '10 players · 4 courts']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: text);
    }
    expect(tester.getSize(find.text('Set up')).height, lessThan(24));
  });

  testWidgets('the lines around the title wrap before they are cut', (
    tester,
  ) async {
    const kicker = 'Lantern winter weekend by the old pier';
    const status = 'Court 2 by the clubhouse';
    for (final scale in [1.0, 2.0]) {
      await _pump(
        tester,
        textScale: scale,
        variant: CatchTopBarVariant.live,
        bar: const CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: 'Ladder',
          kicker: kicker,
          status: status,
          back: CatchTopBarBack(),
          live: 'Live · 7:38 AM',
        ),
      );
      for (final text in [kicker, status]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: '$text, $scale');
      }
    }
  });

  testWidgets('at 200% a label keeps one line over a title of its own', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 2,
      variant: CatchTopBarVariant.live,
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.live,
        title: 'Pickleball Ladder',
        back: CatchTopBarBack(),
        live: 'Live',
        action: CatchTopBarAction(label: 'Set up'),
      ),
    );
    expect(
      tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('Set up'),
              matching: find.byType(RichText),
            ),
          )
          .size
          .height,
      lessThan(48),
    );
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 1024.0]) {
    testWidgets('a live bar cuts and overflows nothing at 200%, $width wide', (
      tester,
    ) async {
      await _pump(
        tester,
        textScale: 2,
        size: Size(width, 844),
        variant: CatchTopBarVariant.live,
        bar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: 'The Lantern Lane wedding weekend',
          status: '10 players · 4 courts',
          back: const CatchTopBarBack(),
          live: 'Live · 11:38 AM',
          actions: [
            CatchIconAction.toolbar(
              icon: CatchIcons.more,
              tooltip: 'More',
              onPressed: () {},
            ),
          ],
          action: const CatchTopBarAction(label: 'Set up'),
          button: const CatchTopBarAction(label: 'Add a guest'),
        ),
      );
      expect(tester.takeException(), isNull);
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('The Lantern Lane wedding weekend'),
          matching: find.byType(RichText),
        ),
      );
      expect(title.didExceedMaxLines, isFalse);
    });
  }

  for (final variant in [CatchTopBarVariant.tool, CatchTopBarVariant.subject]) {
    testWidgets('a ${variant.name} title wraps at 200% and the bar grows', (
      tester,
    ) async {
      await _pump(tester, textScale: 1, variant: variant);
      final oneLineHeight = tester.getSize(find.byType(CatchTopBar)).height;

      await _pump(tester, textScale: 2, variant: variant);
      if (variant == CatchTopBarVariant.subject) {
        // Over its hero the title is hidden; it shows once the page moves.
        await tester.dragFrom(const Offset(195, 700), const Offset(0, -600));
        await pumpUi(tester);
      }
      final paragraph = _titleParagraph(tester);
      expect(paragraph.didExceedMaxLines, isFalse);

      final bar = tester.getRect(find.byType(CatchTopBar));
      final title = tester.getRect(find.text(_title));
      expect(bar.height, greaterThan(oneLineHeight));
      expect(title.top, greaterThanOrEqualTo(bar.top));
      expect(title.bottom, lessThanOrEqualTo(bar.bottom));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no large title is cut: a question, a name, one by two labels', (
    tester,
  ) async {
    const back = CatchTopBarBack();
    for (final bar in const [
      CatchTopBar(
        variant: CatchTopBarVariant.step,
        title: 'What should your guests know before they come?',
        back: back,
        step: CatchTopBarStep(index: 2, total: 5, label: 'Step 2 of 5'),
      ),
      CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'How will you host?',
        action: CatchTopBarAction(label: 'Not now'),
      ),
      CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'The Harbor and Lantern wedding weekend',
        back: back,
      ),
      CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'Guests and answers',
        back: back,
        action: CatchTopBarAction(label: 'Export'),
        button: CatchTopBarAction(label: 'Add person'),
      ),
    ]) {
      await _pump(tester, textScale: 2, variant: bar.variant, bar: bar);
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(bar.title!),
          matching: find.byType(RichText),
        ),
      );
      expect(title.didExceedMaxLines, isFalse, reason: bar.title);
      expect(tester.takeException(), isNull, reason: bar.title);
      expect(
        tester.getRect(find.text(bar.title!)).right,
        lessThanOrEqualTo(390),
        reason: bar.title,
      );
    }
  });

  testWidgets('a long title alone in its bar starts at the top of it', (
    tester,
  ) async {
    await _pump(
      tester,
      textScale: 2,
      variant: CatchTopBarVariant.tabHome,
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Everything that you and your whole team planned',
      ),
    );
    expect(tester.takeException(), isNull);
    final bar = tester.getRect(find.byType(CatchTopBar));
    final title = tester.getRect(
      find.text('Everything that you and your whole team planned'),
    );
    expect(title.top - bar.top, lessThan(CatchTopBarTokens.controlExtent));
  });

  testWidgets('a title that waits for its heading makes the bar no taller', (
    tester,
  ) async {
    Future<double> height(String title) async {
      await _pump(
        tester,
        textScale: 2,
        variant: CatchTopBarVariant.subject,
        bar: CatchTopBar(
          variant: CatchTopBarVariant.subject,
          title: title,
          back: const CatchTopBarBack(),
          actions: [
            CatchIconAction.toolbar(
              icon: CatchIcons.share,
              tooltip: 'Share',
              onPressed: () {},
            ),
          ],
        ),
      );
      return tester.getSize(find.byType(CatchTopBar)).height;
    }

    expect(
      await height('Wednesday morning run along the harbor'),
      await height('Wednesday morning run'),
    );
  });

  testWidgets('a wide title is whole, and what stands beside it gives way', (
    tester,
  ) async {
    const title = 'Harbor quiz night and dinner';
    const event = 'Lantern winter weekend';
    const status = 'Started 7:02 · 38 checked in';
    for (final width in [700.0, 1024.0, 1194.0, 1440.0]) {
      for (final kicker in [null, event]) {
        await _pump(
          tester,
          textScale: 1,
          variant: CatchTopBarVariant.live,
          size: Size(width, 800),
          bar: CatchTopBar(
            variant: CatchTopBarVariant.live,
            title: title,
            kicker: kicker,
            status: '$status $status $status',
            live: 'Live',
            back: const CatchTopBarBack(),
          ),
        );
        final reason = '$width, $kicker';
        expect(tester.takeException(), isNull, reason: reason);
        final shown = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(title),
            matching: find.byType(RichText),
          ),
        );
        expect(shown.didExceedMaxLines, isFalse, reason: reason);
      }
    }
    // A step keeps its position, which stands nowhere else on a wide window.
    await _pump(
      tester,
      textScale: 1,
      variant: CatchTopBarVariant.step,
      size: const Size(620, 800),
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.step,
        title: '$title by the old pier of the harbor',
        back: CatchTopBarBack(),
        step: CatchTopBarStep(index: 2, total: 5, label: 'Step 2 of 5'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Step 2 of 5'), findsOneWidget);
    // With no room for a word of it, the breadcrumb goes, with its "/".
    await _pump(
      tester,
      textScale: 1,
      variant: CatchTopBarVariant.tool,
      size: const Size(620, 800),
      bar: const CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: '$title by the old pier of the harbor',
        kicker: event,
        back: CatchTopBarBack(),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(event), findsNothing);
    expect(find.text('/'), findsNothing);
  });
}
