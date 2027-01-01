// catch_ui: internal
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A page's body as a sliver: at least as tall as the room left on the screen
/// after what comes before it and [clearance], so a page's sole empty state
/// centers without the page scrolling, and as tall as it needs beyond that.
///
/// Unlike [SliverFillRemaining] it never asks the body for its natural height,
/// so the body may hold a LayoutBuilder or a lazy list.
class CatchSliverPageBody extends SingleChildRenderObjectWidget {
  const CatchSliverPageBody({
    super.key,
    required this.clearance,
    required Widget super.child,
  });

  /// What covers the end of the page, which the caller pads after this.
  final double clearance;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverPageBody(clearance);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSliverPageBody).clearance = clearance;
  }
}

class _RenderSliverPageBody extends RenderSliverSingleBoxAdapter {
  _RenderSliverPageBody(this._clearance);

  double _clearance;
  set clearance(double value) {
    if (value == _clearance) return;
    _clearance = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final body = child!
      ..layout(
        constraints.asBoxConstraints(
          minExtent: math.max(
            0,
            constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent -
                _clearance,
          ),
        ),
        parentUsesSize: true,
      );
    final extent = body.size.height;
    final painted = calculatePaintOffset(constraints, from: 0, to: extent);
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: painted,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
      maxPaintExtent: extent,
      hitTestExtent: painted,
      hasVisualOverflow:
          extent > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0,
    );
    setChildParentData(body, constraints, geometry!);
  }
}
