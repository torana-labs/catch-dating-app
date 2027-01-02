// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How wide a button that fills its row is. In a column of up to 600 it fills
/// it. In a wider one it is [lineWidth], as its words need, at least 200, and
/// stands at the start edge.
class CatchButtonWidthLayout extends SingleChildRenderObjectWidget {
  const CatchButtonWidthLayout({
    super.key,
    required this.lineWidth,
    required super.child,
  });

  final double lineWidth;

  @override
  RenderCatchButtonWidthLayout createRenderObject(BuildContext context) =>
      RenderCatchButtonWidthLayout(lineWidth, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchButtonWidthLayout renderObject,
  ) => renderObject
    ..lineWidth = lineWidth
    ..textDirection = Directionality.of(context);
}

class RenderCatchButtonWidthLayout extends RenderAligningShiftedBox {
  RenderCatchButtonWidthLayout(this._lineWidth, TextDirection textDirection)
    : super(
        alignment: AlignmentDirectional.centerStart,
        textDirection: textDirection,
      );

  double _lineWidth;
  set lineWidth(double value) {
    if (_lineWidth == value) return;
    _lineWidth = value;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    if (constraints.maxWidth <= CatchButtonTokens.fillMaxWidth ||
        !constraints.hasBoundedWidth) {
      return constraints;
    }
    return constraints.copyWith(
      minWidth: 0,
      maxWidth: _lineWidth.clamp(
        CatchButtonTokens.fillMinWidth,
        CatchButtonTokens.fillMaxWidth,
      ),
    );
  }

  Size _sizeFor(BoxConstraints constraints, Size child) =>
      constraints.constrain(
        constraints.hasBoundedWidth
            ? Size(math.max(child.width, constraints.maxWidth), child.height)
            : child,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeFor(
    constraints,
    child!.getDryLayout(_childConstraints(constraints)),
  );

  @override
  void performLayout() {
    child!.layout(_childConstraints(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, child!.size);
    alignChild();
  }
}
