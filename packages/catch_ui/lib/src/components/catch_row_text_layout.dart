// catch_ui: internal
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks where a row's text starts, so the line between two rows can start
/// there too and leave the picture or icon beside it clear.
class CatchRowTextLayout extends SingleChildRenderObjectWidget {
  const CatchRowTextLayout({required Widget super.child, super.key});

  @override
  RenderCatchRowText createRenderObject(BuildContext context) =>
      RenderCatchRowText();
}

class RenderCatchRowText extends RenderProxyBox {
  /// The first row text inside [node], or null when there is none. With
  /// [outsideBoxes] it looks only at what comes first in a column, and not
  /// inside a filled or outlined box.
  static RenderCatchRowText? firstIn(
    RenderObject node, {
    bool outsideBoxes = false,
  }) {
    if (node is RenderCatchRowText) return node.hasSize ? node : null;
    if (outsideBoxes && _isBox(node)) return null;
    RenderCatchRowText? found;
    if (outsideBoxes && node is RenderFlex && node.direction == Axis.vertical) {
      // Only what comes first sits under the heading. A child with no height
      // leaves the next one where it was.
      var first = node.firstChild;
      for (
        var next = first == null ? null : node.childAfter(first);
        next != null && _topOf(next) == _topOf(first!);
        next = node.childAfter(next)
      ) {
        first = next;
      }
      return first == null ? null : firstIn(first, outsideBoxes: true);
    }
    node.visitChildren(
      (child) => found ??= firstIn(child, outsideBoxes: outsideBoxes),
    );
    return found;
  }

  static double _topOf(RenderBox child) =>
      (child.parentData! as BoxParentData).offset.dy;

  static bool _isBox(RenderObject node) => switch (node) {
    RenderDecoratedBox(
      decoration: BoxDecoration(:final color, :final border),
    ) =>
      (color != null && color.a > 0) || border is Border && border.isUniform,
    RenderDecoratedBox() || RenderClipRRect() => true,
    _ => false,
  };
}
