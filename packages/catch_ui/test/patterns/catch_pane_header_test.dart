import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';
import '../support/tooltip_finder.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets("a pane's header has the back and the actions of a top bar", (
    tester,
  ) async {
    final pressed = <String>[];
    Widget page(Widget child) => MaterialApp(
      theme: CatchTheme.light,
      home: CatchRoot(
        child: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 620, child: child),
          ),
        ),
      ),
    );
    final back = CatchTopBarBack(onPressed: () => pressed.add('back'));
    final action = CatchTopBarAction(
      label: 'Export',
      onPressed: () => pressed.add('export'),
    );
    final button = CatchTopBarAction(
      label: 'Message',
      onPressed: () => pressed.add('message'),
    );
    final actions = [
      CatchIconAction.toolbar(
        icon: CatchIcons.search,
        tooltip: 'Search',
        onPressed: () => pressed.add('search'),
      ),
    ];

    List<(Type, Size)> pieces(Type bar) => [
      for (final element
          in find
              .descendant(
                of: find.byType(bar),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is CatchButton || widget is CatchIconAction,
                ),
              )
              .evaluate())
        (element.widget.runtimeType, element.size!),
    ];

    await tester.pumpWidget(
      page(
        CatchPaneHeader(
          title: 'People',
          back: back,
          action: action,
          button: button,
          actions: actions,
        ),
      ),
    );
    final inPane = pieces(CatchPaneHeader);
    expect(tester.takeException(), isNull);

    final title = tester.getRect(find.textContaining('People'));
    final order = [
      title.right,
      tester.getRect(findByTooltip('Search')).left,
      tester.getRect(find.text('Export')).left,
      tester.getRect(find.text('Message')).left,
    ];
    expect(order, [...order]..sort());

    await tester.tap(findByTooltip('Search'));
    await tester.tap(find.text('Export'));
    await tester.tap(find.text('Message'));
    await tester.tap(findByTooltip('Back'));
    expect(pressed, ['search', 'export', 'message', 'back']);

    await tester.pumpWidget(
      page(
        CatchTopBar(
          title: 'People',
          variant: CatchTopBarVariant.tool,
          back: back,
          action: action,
          button: button,
          actions: actions,
        ),
      ),
    );
    expect(inPane, hasLength(4));
    expect(inPane, pieces(CatchTopBar));
  });

  testWidgets('in a narrow pane the breadcrumb goes before the title', (
    tester,
  ) async {
    Future<void> show(double width) => tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchRoot(
          child: Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CatchPaneHeader(
                  title: 'Rhea',
                  kicker: 'The Mehra family side',
                  back: const CatchTopBarBack(),
                  button: CatchTopBarAction(
                    label: 'Hand back to us',
                    onPressed: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    RenderParagraph title() => tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.textContaining('Rhea'),
        matching: find.byType(RichText),
      ),
    );

    await show(700);
    expect(find.textContaining('The Mehra family side / Rhea'), findsOneWidget);
    for (final width in [360.0, 300.0]) {
      await show(width);
      expect(tester.takeException(), isNull, reason: '$width');
      expect(find.textContaining('Mehra'), findsNothing, reason: '$width');
      expect(title().didExceedMaxLines, isFalse, reason: '$width');
      expect(find.text('Hand back to us'), findsOneWidget);
    }
  });

  testWidgets('at 200% a title wraps in a narrow pane', (tester) async {
    const title = 'Guest messages and replies';
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: CatchRoot(
            size: CatchWindowSize.expanded,
            child: Material(
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 360,
                  child: CatchPaneHeader(
                    title: title,
                    back: CatchTopBarBack(onPressed: () {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(title), matching: find.byType(RichText)),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });
}
