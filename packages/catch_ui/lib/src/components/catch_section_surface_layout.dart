// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The room above and below what a section's box holds.
///
/// A row brings its own clear space, so it meets the box's edge, and so does
/// anything with padding around it. A paragraph,
/// a chip or a map brings none and gets [CatchSpacing.s4], as at the sides.
/// [above] and [below] name the sides that need it: beside a line, a bar gets
/// the same room it gets beside the box's edge.
class CatchSectionSurfaceLayout extends SingleChildRenderObjectWidget {
  const CatchSectionSurfaceLayout({
    super.key,
    this.above = true,
    this.below = true,
    required Widget super.child,
  });

  final bool above;
  final bool below;

  @override
  RenderCatchSectionSurface createRenderObject(BuildContext context) =>
      RenderCatchSectionSurface(above: above, below: below);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchSectionSurface renderObject,
  ) => renderObject
    ..above = above
    ..below = below;
}

class RenderCatchSectionSurface extends RenderShiftedBox {
  RenderCatchSectionSurface({required this._above, required this._below})
    : super(null);

  bool _above;
  set above(bool value) {
    if (_above == value) return;
    _above = value;
    markNeedsLayout();
  }

  bool _below;
  set below(bool value) {
    if (_below == value) return;
    _below = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    // Nothing to show: a feature widget with no rows leaves no empty box.
    if (child.size.height == 0) {
      (child.parentData! as BoxParentData).offset = Offset.zero;
      size = constraints.constrain(Size(child.size.width, 0));
      return;
    }
    final first = RenderCatchRowText.firstIn(child, outsideBoxes: true);
    final last = RenderCatchRowText.lastIn(child);
    final padding = _paddingOf(child);
    final above = first == null
        ? padding.top
        : first.localToGlobal(Offset.zero, ancestor: child).dy;
    final below = last == null
        ? padding.bottom
        : child.size.height -
              last
                  .localToGlobal(Offset(0, last.textHeight), ancestor: child)
                  .dy;
    const own = CatchSpacing.micro10;
    final top = !_above || above >= own ? 0.0 : CatchSpacing.s4;
    final bottom = !_below || below >= own ? 0.0 : CatchSpacing.s4;
    (child.parentData! as BoxParentData).offset = Offset(0, top);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + top + bottom),
    );
  }

  /// The padding [box] puts around all it holds: room of its own, as a row's.
  static EdgeInsets _paddingOf(RenderBox? box) => switch (box) {
    RenderPadding(:final padding, :final textDirection) => padding.resolve(
      textDirection,
    ),
    RenderProxyBox(:final child) => _paddingOf(child),
    _ => EdgeInsets.zero,
  };
}
