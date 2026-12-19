import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the guest press and drag [child] to a drop target that accepts [data].
///
/// While it moves, a copy of [child] at the same width follows the finger and
/// the original stays in place, dimmed, until the drag ends. A drop target is
/// a plain `DragTarget<T>`. When [enabled] is false, [child] shows as it is
/// and cannot be dragged.
class CatchDragSurface<T extends Object> extends StatelessWidget {
  const CatchDragSurface({
    super.key,
    required this.data,
    required this.child,
    this.enabled = true,
  });

  /// What a drop target receives.
  final T data;

  /// What the guest drags; it also draws the copy that follows the finger.
  final Widget child;

  /// Whether [child] can be dragged right now.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return LayoutBuilder(
      builder: (context, constraints) => Draggable<T>(
        data: data,
        feedback: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: constraints.hasBoundedWidth
                ? constraints.maxWidth
                : CatchLayout.maxContentWidth,
            child: child,
          ),
        ),
        childWhenDragging: Opacity(
          opacity: CatchOpacity.disabledControl,
          child: child,
        ),
        child: child,
      ),
    );
  }
}
