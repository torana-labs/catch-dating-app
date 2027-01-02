// catch_ui: internal
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks the part of a row that takes its taps, so a [CatchRowTapLayout] around
/// the row can hand it the taps that land beside it.
class CatchRowTapMarker extends SingleChildRenderObjectWidget {
  const CatchRowTapMarker({super.key, required Widget super.child});

  @override
  RenderCatchRowTapMarker createRenderObject(BuildContext context) =>
      RenderCatchRowTapMarker();
}

class RenderCatchRowTapMarker extends RenderProxyBox {
  /// Adds the row's own listeners, and nothing that stands inside the row: a
  /// tap beside a row's button opens the row, as one on the row does.
  void addTo(BoxHitTestResult result, Offset position) {
    final listeners = <RenderBox>[];
    for (RenderBox? box = child; box is RenderProxyBox; box = box.child) {
      listeners.add(box);
    }
    for (final box in listeners.reversed) {
      result.add(BoxHitTestEntry(box, position));
    }
  }
}

/// A box whose rows stand [inset] in from its sides. A tap in that margin is a
/// tap on the row beside it, which also fills the margin while it is pressed.
class CatchRowTapLayout extends SingleChildRenderObjectWidget {
  const CatchRowTapLayout({
    super.key,
    required this.inset,
    required Widget super.child,
  });

  final double inset;

  @override
  RenderCatchRowTapLayout createRenderObject(BuildContext context) =>
      RenderCatchRowTapLayout(inset);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchRowTapLayout renderObject,
  ) => renderObject.inset = inset;
}

class RenderCatchRowTapLayout extends RenderProxyBox {
  RenderCatchRowTapLayout(this.inset);

  double inset;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTestChildren(result, position: position)) return true;
    final inside = position.dx < inset
        ? inset
        : position.dx >= size.width - inset
        ? size.width - inset - 1
        : null;
    if (inside == null) return false;
    final beside = BoxHitTestResult();
    super.hitTestChildren(beside, position: Offset(inside, position.dy));
    final row = beside.path
        .map((entry) => entry.target)
        .whereType<RenderCatchRowTapMarker>()
        .firstOrNull;
    if (row == null) return false;
    return result.addWithPaintTransform(
      transform: row.getTransformTo(this),
      position: position,
      hitTest: (result, position) {
        row.addTo(result, position);
        return true;
      },
    );
  }
}
