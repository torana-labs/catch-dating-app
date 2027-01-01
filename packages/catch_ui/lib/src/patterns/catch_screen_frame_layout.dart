// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/rendering.dart';

/// The parts of the frame, in the order a screen reader reads them. The top
/// bar is one only where the page scrolls under it.
enum CatchScreenPlacement {
  topBar,
  body,
  floatingAction,
  dock;

  /// Sorts the parts while one lies over another; otherwise the platform's own
  /// order stands. Each part keeps what it holds as nodes of their own, or a
  /// bar's one button would merge with its title.
  OrdinalSortKey get readingOrder => OrdinalSortKey(index.toDouble());
}

/// Lays the top bar, the dock and the floating action out first, then the body:
/// the whole frame for a dock over the body, and the space above it for a dock
/// below. A top bar here always lies over the body.
class CatchScreenFrameLayout extends MultiChildLayoutDelegate {
  CatchScreenFrameLayout({required this.overBody, required this.clearance});

  final bool overBody;

  /// What the shell's bar or the device covers when there is no dock.
  final double clearance;

  @override
  void performLayout(Size size) {
    var coveredTop = 0.0;
    if (hasChild(CatchScreenPlacement.topBar)) {
      coveredTop = layoutChild(
        CatchScreenPlacement.topBar,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: size.height,
        ),
      ).height;
      positionChild(CatchScreenPlacement.topBar, Offset.zero);
    }

    final hasDock = hasChild(CatchScreenPlacement.dock);
    final dock = hasDock
        ? layoutChild(
            CatchScreenPlacement.dock,
            BoxConstraints(
              minWidth: size.width,
              maxWidth: size.width,
              maxHeight: size.height,
            ),
          )
        : Size.zero;
    final top = size.height - dock.height;
    if (hasDock) positionChild(CatchScreenPlacement.dock, Offset(0, top));

    var actionExtent = 0.0;
    if (hasChild(CatchScreenPlacement.floatingAction)) {
      final action = layoutChild(
        CatchScreenPlacement.floatingAction,
        BoxConstraints(
          maxWidth: math.max(
            0,
            size.width - CatchLayout.pageBodyHorizontalGutters,
          ),
          maxHeight: size.height,
        ),
      );
      actionExtent = action.height + CatchComponentLayout.floatingActionGap;
      positionChild(
        CatchScreenPlacement.floatingAction,
        Offset(
          (size.width - action.width) / 2,
          (hasDock ? top : size.height - clearance) - actionExtent,
        ),
      );
    }

    final bodySize = overBody ? size : Size(size.width, top);
    layoutChild(
      CatchScreenPlacement.body,
      CatchScreenBodyConstraints(
        size: bodySize,
        coveredTop: coveredTop,
        covered: hasDock || actionExtent > 0
            ? actionExtent +
                  (!hasDock
                      ? clearance
                      : overBody
                      ? dock.height
                      : 0)
            : null,
      ),
    );
    positionChild(CatchScreenPlacement.body, Offset.zero);
  }

  @override
  bool shouldRelayout(CatchScreenFrameLayout oldDelegate) =>
      overBody != oldDelegate.overBody || clearance != oldDelegate.clearance;
}

/// The size of a body, and how much of its start the top bar covers and of its
/// end the dock and the floating action do; null without either.
class CatchScreenBodyConstraints extends BoxConstraints {
  CatchScreenBodyConstraints({
    required Size size,
    required this.coveredTop,
    required this.covered,
  }) : super.tight(size);

  final double coveredTop;
  final double? covered;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is CatchScreenBodyConstraints &&
      other.coveredTop == coveredTop &&
      other.covered == covered;

  @override
  int get hashCode => Object.hash(super.hashCode, coveredTop, covered);
}
