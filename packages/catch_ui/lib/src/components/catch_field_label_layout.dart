// catch_ui: internal
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A field's name and the word after it, such as " · Optional". Where both
/// don't fit side by side, the word drops under the name and leaves its first
/// [separatorWidth], the dot, behind.
class CatchFieldLabelLayout extends Wrap {
  CatchFieldLabelLayout({
    super.key,
    required Widget label,
    required Widget suffix,
    required this.separatorWidth,
  }) : super(children: [label, suffix]);

  final double separatorWidth;

  @override
  RenderWrap createRenderObject(BuildContext context) =>
      _RenderFieldLabelLayout(separatorWidth, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderWrap renderObject) {
    (renderObject as _RenderFieldLabelLayout)
      ..separatorWidth = separatorWidth
      ..textDirection = Directionality.of(context);
  }
}

class _RenderFieldLabelLayout extends RenderWrap {
  _RenderFieldLabelLayout(this._separatorWidth, TextDirection direction)
    : super(textDirection: direction);

  double _separatorWidth;
  set separatorWidth(double value) {
    if (_separatorWidth == value) return;
    _separatorWidth = value;
    markNeedsLayout();
  }

  bool _dropped = false;

  @override
  void performLayout() {
    super.performLayout();
    final suffix = lastChild;
    _dropped = false;
    if (suffix == null) return;
    final place = suffix.parentData! as WrapParentData;
    if (place.offset.dy <= 0) return;
    _dropped = true;
    place.offset += Offset(
      textDirection == TextDirection.rtl ? _separatorWidth : -_separatorWidth,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_dropped) return super.paint(context, offset);
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
    );
  }
}
