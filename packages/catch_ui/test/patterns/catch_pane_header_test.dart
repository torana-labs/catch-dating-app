import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
      tester.getRect(find.byTooltip('Search')).left,
      tester.getRect(find.text('Export')).left,
      tester.getRect(find.text('Message')).left,
    ];
    expect(order, [...order]..sort());

    await tester.tap(find.byTooltip('Search'));
    await tester.tap(find.text('Export'));
    await tester.tap(find.text('Message'));
    await tester.tap(find.byType(CatchIconAction).first);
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
}
