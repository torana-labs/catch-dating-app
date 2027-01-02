import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A message in a page has one look, whatever it says: the icon, the words and
/// one or two buttons that are the same under every message.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget notice, {
    CatchThemeMode theme = CatchThemeMode.day,
    double textScale = 1,
    bool measured = true,
  }) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme == CatchThemeMode.night
            ? CatchTheme.dark
            : CatchTheme.light,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 1200),
            textScaler: TextScaler.linear(textScale),
          ),
          child: CatchRoot(
            theme: theme,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: measured ? IntrinsicHeight(child: notice) : notice,
            ),
          ),
        ),
      ),
    );
  }

  Finder face() => find.byKey(const ValueKey('catch_button.face'));
  Color fill(WidgetTester tester, Finder box) =>
      (tester.widget<DecoratedBox>(box).decoration as BoxDecoration).color!;

  for (final theme in [CatchThemeMode.day, CatchThemeMode.night]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets(
        'every tone has the same shape, ${theme.name} at $textScale',
        (tester) async {
          Size? first;
          for (final tone in CatchNoticeTone.values) {
            await pump(
              tester,
              CatchNotice.inline(
                tone: tone,
                title: 'The start time moved',
                body: 'Everyone who booked gets a message about the new time.',
                actions: [CatchNoticeAction(label: 'See it', onPressed: () {})],
              ),
              theme: theme,
              textScale: textScale,
            );
            final size = tester.getSize(find.byType(CatchNotice));
            expect(size, first ??= size, reason: tone.name);

            final notice = tester.getRect(find.byType(CatchNotice));
            final icon = tester.getRect(find.byType(Icon));
            final title = tester.getRect(find.text('The start time moved'));
            final body = tester.getRect(find.textContaining('Everyone'));
            expect(icon.left - notice.left, CatchSpacing.s4);
            expect(title.left - icon.right, CatchSpacing.s3);
            expect(body.left, title.left);
            expect(notice.right - body.right, CatchSpacing.s4);
            expect(tester.getRect(face()).left, title.left);
            expect(tester.getRect(face()).top - body.bottom, CatchSpacing.s3);
            expect(
              notice.bottom - tester.getRect(face()).bottom,
              CatchSpacing.s4,
            );
            for (final text in tester.renderObjectList<RenderParagraph>(
              find.byType(RichText),
            )) {
              expect(text.didExceedMaxLines, isFalse);
            }
            expect(tester.takeException(), isNull);
          }
        },
      );
    }

    testWidgets('its buttons are the one a row ends in, ${theme.name}', (
      tester,
    ) async {
      await pump(
        tester,
        CatchNotice.inline(
          tone: CatchNoticeTone.warning,
          body: 'No car is there yet.',
          actions: [
            CatchNoticeAction(label: 'Call them', onPressed: () {}),
            CatchNoticeAction(label: 'Tell them', onPressed: () {}),
          ],
        ),
        theme: theme,
      );
      final tokens = CatchTokens.of(tester.element(find.byType(CatchNotice)));
      expect(face(), findsNWidgets(2));
      for (var index = 0; index < 2; index += 1) {
        expect(
          tester.getSize(face().at(index)).height,
          CatchButtonTokens.rowHeight,
        );
        expect(fill(tester, face().at(index)), tokens.nested);
      }
      for (final button in tester.renderObjectList<RenderBox>(
        find.byType(CatchButton),
      )) {
        expect(button.size.height, greaterThanOrEqualTo(44));
      }
    });
  }

  for (final theme in [CatchThemeMode.day, CatchThemeMode.night]) {
    testWidgets(
      'in a grey box a message has no box of its own, ${theme.name}',
      (tester) async {
        final notice = CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          body: 'Practice payments are free.',
          actions: [CatchNoticeAction(label: 'See them', onPressed: () {})],
        );
        final box = find.descendant(
          of: find.byType(CatchNotice),
          matching: find.byType(DecoratedBox),
        );
        await pump(tester, notice, theme: theme);
        final tokens = CatchTokens.of(tester.element(find.byType(CatchNotice)));
        expect(fill(tester, box.first), tokens.tile);
        expect(fill(tester, face()), tokens.nested);

        await pump(tester, CatchSurface(child: notice), theme: theme);
        final look = tester.widget<DecoratedBox>(box.first).decoration;
        expect((look as BoxDecoration).color, isNull);
        expect(fill(tester, face()), tokens.nested);
        // Its icon stands on the box's own text edge.
        expect(
          tester.getTopLeft(find.byType(Icon)).dx -
              tester.getTopLeft(find.byType(CatchSurface)).dx,
          CatchSpacing.s4,
        );
      },
    );

    testWidgets('a message that floats shows its icon circle, ${theme.name}', (
      tester,
    ) async {
      for (final tone in CatchNoticeTone.values) {
        await pump(
          tester,
          CatchNotice(
            dismissLabel: 'Dismiss',
            notice: CatchNoticeData(
              id: tone.name,
              title: 'Draft kept',
              tone: tone,
              actionLabel: 'Open',
              onAction: () {},
            ),
          ),
          theme: theme,
          measured: false,
        );
        final tokens = CatchTokens.of(tester.element(find.byType(CatchNotice)));
        final card = theme == CatchThemeMode.night
            ? tokens.tile
            : tokens.ground;
        final boxes = find.descendant(
          of: find.byType(CatchNotice),
          matching: find.byType(DecoratedBox),
        );
        expect(fill(tester, boxes.at(0)), card);
        final circle = find.ancestor(
          of: find.byIcon(tone.icon),
          matching: find.byType(DecoratedBox),
        );
        expect(fill(tester, circle.first), isNot(card), reason: tone.name);
        expect(fill(tester, face()), isNot(card), reason: tone.name);
      }
    });
  }

  testWidgets('a running action takes no second press', (tester) async {
    var sent = 0;
    Widget notice(CatchButtonStatus status) => CatchNotice.inline(
      body: '2 changes are waiting on this phone.',
      tone: CatchNoticeTone.warning,
      actions: [
        CatchNoticeAction(
          label: 'Send now',
          onPressed: () => sent += 1,
          status: status,
        ),
      ],
    );
    await pump(tester, notice(CatchButtonStatus.idle));
    await tester.tap(find.text('Send now'));
    expect(sent, 1);
    await pump(tester, notice(CatchButtonStatus.loading));
    await tester.tap(find.byType(CatchButton));
    expect(sent, 1);
  });

  testWidgets('something that went wrong is read out, the rest is not', (
    tester,
  ) async {
    for (final tone in CatchNoticeTone.values) {
      await pump(tester, CatchNotice.inline(tone: tone, body: 'Not saved.'));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
        tone == CatchNoticeTone.danger ? findsOneWidget : findsNothing,
      );
    }
  });

  test('takes two actions at most', () {
    CatchNoticeAction action(String label) =>
        CatchNoticeAction(label: label, onPressed: () {});
    expect(
      () => CatchNotice.inline(
        body: 'No car is there yet.',
        actions: [action('Call'), action('Write'), action('Wait')],
      ),
      throwsAssertionError,
    );
  });
}
