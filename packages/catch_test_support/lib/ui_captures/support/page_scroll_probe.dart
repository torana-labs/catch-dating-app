import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Checks the page on screen against the one-page-scroll-owner rule
/// (docs/app_architecture.md): the page scrolls, no vertical scroll that can
/// move sits inside another, and at the end of each page scroll nothing is
/// left under the floating tab bar.
///
/// Call it once the page has laid out, with the shell drawing its bar. It
/// scrolls each outermost vertical scroll to its end.
Future<void> expectOnePageScrollOwner(WidgetTester tester) async {
  final scrolls = _movableVerticalScrolls(tester);
  expect(
    scrolls,
    isNotEmpty,
    reason: 'The page has no vertical scroll: on a short window it overflows.',
  );

  final nested = [
    for (final scroll in scrolls)
      if (_movableVerticalAncestor(scroll) case final outer?) (scroll, outer),
  ];
  expect(
    nested.map((pair) => '${_describe(pair.$1)} inside ${_describe(pair.$2)}'),
    isEmpty,
    reason:
        'A vertical scroll inside another is a second page scroll: put the '
        'body that scrolls itself in CatchScreen.fixed or '
        'CatchScreenView.fixed, or stop the inner one scrolling.',
  );

  final bar = find.byWidgetPredicate((widget) => widget is CatchTabBar);
  expect(bar, findsOneWidget, reason: 'The shell draws one tab bar.');
  final barTop = tester.getRect(bar).top;

  for (final scroll in scrolls) {
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
  }
  await tester.pump();

  final covered = _textUnderBar(tester, barTop);
  expect(
    covered,
    isEmpty,
    reason:
        'At the end of the page scroll the floating tab bar starts at '
        '${barTop.toStringAsFixed(1)}: the page must end clear of it '
        '(CatchTabViewportScope.scrollTerminalClearanceOf).',
  );
}

/// The text on screen, at the end of each page scroll, that ends below
/// [barTop].
List<String> _textUnderBar(WidgetTester tester, double barTop) {
  final covered = <String>[];
  for (final scroll in _movableVerticalScrolls(tester)) {
    final viewport = _globalRect(scroll.context.findRenderObject()!);
    void visit(Element element) {
      final renderObject = element.renderObject;
      if (element.widget is RichText &&
          renderObject is RenderParagraph &&
          renderObject.attached &&
          renderObject.hasSize) {
        final rect = _globalRect(renderObject);
        // Text the scroll has moved out of its viewport is not on the page.
        if (rect.bottom > viewport.top && rect.top < viewport.bottom) {
          if (rect.bottom > barTop + 0.5) {
            covered.add(
              '"${renderObject.text.toPlainText()}" ends at '
              '${rect.bottom.toStringAsFixed(1)}',
            );
          }
        }
      }
      element.visitChildren(visit);
    }

    scroll.context.visitChildElements(visit);
  }
  return covered;
}

/// The vertical scrolls on screen whose physics let them move, outermost
/// first.
List<ScrollableState> _movableVerticalScrolls(WidgetTester tester) => [
  for (final scroll in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  ))
    if (_isMovableVertical(scroll)) scroll,
];

bool _isMovableVertical(ScrollableState scroll) {
  if (axisDirectionToAxis(scroll.axisDirection) != Axis.vertical) {
    return false;
  }
  for (
    ScrollPhysics? physics = scroll.position.physics;
    physics != null;
    physics = physics.parent
  ) {
    if (physics is NeverScrollableScrollPhysics) return false;
  }
  return true;
}

ScrollableState? _movableVerticalAncestor(ScrollableState scroll) {
  ScrollableState? outer;
  scroll.context.visitAncestorElements((element) {
    if (element is StatefulElement &&
        element.state is ScrollableState &&
        _isMovableVertical(element.state as ScrollableState)) {
      outer = element.state as ScrollableState;
      return false;
    }
    return true;
  });
  return outer;
}

String _describe(ScrollableState scroll) {
  var owner = 'a scroll';
  scroll.context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is CatchPane) {
      owner = 'a CatchPane';
      return false;
    }
    if (widget is ScrollView || widget is SingleChildScrollView) {
      owner = 'a ${widget.runtimeType}';
      return false;
    }
    return element.widget is! Scrollable;
  });
  return '$owner (${scroll.position.maxScrollExtent.toStringAsFixed(0)} px '
      'to scroll)';
}

Rect _globalRect(RenderObject renderObject) {
  final box = renderObject as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}
