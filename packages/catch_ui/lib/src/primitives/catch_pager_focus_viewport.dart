import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Stops descendant focus/caret reveal requests at a horizontal pager page.
class CatchPagerFocusViewport extends SingleChildRenderObjectWidget {
  const CatchPagerFocusViewport({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCatchPagerFocusViewport();
  }
}

class _RenderCatchPagerFocusViewport extends RenderProxyBox {
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = CatchMotion.none,
    Curve curve = CatchMotion.easeCurve,
  }) {
    // Inner vertical scrollables receive showOnScreen before this boundary.
    // Do not forward the request to the enclosing horizontal pager.
  }
}
