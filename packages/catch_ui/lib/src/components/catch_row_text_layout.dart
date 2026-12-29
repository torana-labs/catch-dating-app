// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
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

/// Sets a section's content one step under its heading.
///
/// A row brings its own clear space above its text, so it starts right under
/// the heading; anything else (a box, a paragraph, a map) gets [gap]. Every
/// heading then sits as close to what it names, whatever that is.
class CatchSectionContentLayout extends SingleChildRenderObjectWidget {
  const CatchSectionContentLayout({
    super.key,
    required this.gap,
    required Widget super.child,
  });

  final double gap;

  @override
  RenderCatchSectionContent createRenderObject(BuildContext context) =>
      RenderCatchSectionContent(gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchSectionContent renderObject,
  ) => renderObject.gap = gap;
}

class RenderCatchSectionContent extends RenderShiftedBox {
  RenderCatchSectionContent(this._gap) : super(null);

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    final text = RenderCatchRowText.firstIn(child, outsideBoxes: true);
    // Every row leaves at least a compact row's space above its text.
    final top = text == null
        ? 0.0
        : text.localToGlobal(Offset.zero, ancestor: child).dy;
    final above = top >= CatchSpacing.micro10 ? 0.0 : _gap;
    (child.parentData! as BoxParentData).offset = Offset(0, above);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + above),
    );
  }
}

/// The line between two rows of a section. It starts where their text starts:
/// at the nearer of the two when they differ, and at the edge beside a row
/// that marks no text.
///
/// It reads the rows it sits between in the same column, whatever feature
/// widgets wrap them, so no row has to say how wide its picture is.
class CatchRowDividerLayout extends SingleChildRenderObjectWidget {
  const CatchRowDividerLayout({required Widget super.child, super.key});

  @override
  RenderCatchRowDivider createRenderObject(BuildContext context) =>
      RenderCatchRowDivider(Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchRowDivider renderObject,
  ) => renderObject.textDirection = Directionality.of(context);
}

class RenderCatchRowDivider extends RenderProxyBox {
  RenderCatchRowDivider(this._textDirection);

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  /// How far in from the row's start edge the line begins.
  double get inset {
    final data = parentData;
    if (data is! ContainerBoxParentData<RenderBox>) return 0;
    final before = data.previousSibling;
    final after = data.nextSibling;
    if (before == null) return 0;
    final start = after == null
        ? _textStart(before)
        : math.min(_textStart(before), _textStart(after));
    // Past half the row the text is a column of its own, not a lead's.
    return start > size.width / 2 ? 0 : start;
  }

  double _textStart(RenderBox row) {
    final text = RenderCatchRowText.firstIn(row);
    if (text == null) return 0;
    final left = text.localToGlobal(Offset.zero, ancestor: row).dx;
    return math.max(
      0,
      _textDirection == TextDirection.ltr
          ? left
          : row.size.width - left - text.size.width,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final start = inset;
    if (start == 0) return super.paint(context, offset);
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(
        _textDirection == TextDirection.ltr ? start : 0,
        0,
        size.width - start,
        size.height,
      ),
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}
