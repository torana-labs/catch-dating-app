// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The room above and below what a section's box holds.
///
/// A row brings its own clear space, so it meets the box's edge. A paragraph,
/// a chip or a map brings none and gets [CatchSpacing.s4], as at the sides.
class CatchSectionSurfaceLayout extends SingleChildRenderObjectWidget {
  const CatchSectionSurfaceLayout({super.key, required Widget super.child});

  @override
  RenderCatchSectionSurface createRenderObject(BuildContext context) =>
      RenderCatchSectionSurface();
}

class RenderCatchSectionSurface extends RenderShiftedBox {
  RenderCatchSectionSurface() : super(null);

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
    final above = first == null
        ? 0.0
        : first.localToGlobal(Offset.zero, ancestor: child).dy;
    final below = last == null
        ? 0.0
        : child.size.height -
              last
                  .localToGlobal(Offset(0, last.textHeight), ancestor: child)
                  .dy;
    const own = CatchSpacing.micro10;
    final top = above >= own ? 0.0 : CatchSpacing.s4;
    final bottom = below >= own ? 0.0 : CatchSpacing.s4;
    (child.parentData! as BoxParentData).offset = Offset(0, top);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + top + bottom),
    );
  }
}
