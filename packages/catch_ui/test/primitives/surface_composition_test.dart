import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    double scale = 1,
  }) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? CatchTheme.dark : CatchTheme.light,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SingleChildScrollView(
              child: Padding(padding: const EdgeInsets.all(20), child: child),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void readable(WidgetTester tester) {
    expect(tester.takeException(), isNull);
    for (final paragraph in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    )) {
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: paragraph.text.toPlainText(),
      );
    }
  }

  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'inline empty body uses the full lane, dark=$dark scale=$scale',
        (tester) async {
          await mount(
            tester,
            CatchEmptyState(
              icon: CatchIcons.insights,
              title: 'Waiting for attendee feedback',
              message:
                  'The report appears once attendees share feedback. There is no signal to summarize yet.',
              variant: CatchEmptyStateVariant.inline,
              padding: EdgeInsets.zero,
            ),
            dark: dark,
            scale: scale,
          );
          final bounds = tester.getRect(find.byType(CatchEmptyState));
          final body = tester.getRect(
            find.textContaining('The report appears'),
          );
          final title = tester.getRect(
            find.text('Waiting for attendee feedback'),
          );
          expect(body.left, bounds.left);
          expect(body.width, bounds.width);
          expect(body.top, greaterThan(title.bottom));
          expect(find.byType(CatchPaintSurface), findsNothing);
          readable(tester);
        },
      );
    }
  }

  testWidgets('message-only empty copy omits the decorative icon', (
    tester,
  ) async {
    await mount(
      tester,
      CatchEmptyState(
        icon: CatchIcons.insights,
        message: 'No reviews yet.',
        variant: CatchEmptyStateVariant.inline,
        padding: EdgeInsets.zero,
      ),
    );
    expect(find.byType(Icon), findsNothing);
    readable(tester);
  });
}
