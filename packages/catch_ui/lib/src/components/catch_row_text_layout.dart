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
  /// The text's height, kept here because a box further out may read it while
  /// it lays out, and may not read [size] then.
  double get textHeight => _textHeight;
  double _textHeight = 0;

  @override
  void performLayout() {
    super.performLayout();
    _textHeight = size.height;
  }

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

  /// The row text at the end of [node], or null when a column ends in
  /// something else.
  static RenderCatchRowText? lastIn(RenderObject node) {
    if (node is RenderCatchRowText) return node.hasSize ? node : null;
    if (_isBox(node)) return null;
    if (node is RenderFlex && node.direction == Axis.vertical) {
      var last = node.lastChild;
      while (last != null && _drawsNothing(last)) {
        last = node.childBefore(last);
      }
      return last == null ? null : lastIn(last);
    }
    RenderCatchRowText? found;
    node.visitChildren((child) => found = lastIn(child) ?? found);
    return found;
  }

  /// A feature row with nothing to show, which leaves an empty box behind, or
  /// the folded part of a field that opens.
  static bool _drawsNothing(RenderObject? child) => switch (child) {
    RenderConstrainedBox(:final additionalConstraints)
        when additionalConstraints.maxHeight == 0 =>
      true,
    RenderOffstage(offstage: true) => true,
    RenderProxyBox(:final child) => _drawsNothing(child),
    _ => false,
  };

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
