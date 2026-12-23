import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:material_ui/material_ui.dart';

/// The one action that floats over a page, such as Explore's Map: an ink pill
/// with a glyph and a word.
///
/// A page has at most one. It goes in the screen frame's `floatingAction`
/// slot, which centers it above whatever covers the bottom of the page and
/// lets the last row scroll clear of it. With no [onPressed] it is not shown,
/// so it has no disabled look.
class CatchFloatingAction extends StatefulWidget {
  const CatchFloatingAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  /// The word on the pill, which is also its name to a screen reader.
  final String label;
  final IconData icon;

  /// Null shows nothing at all.
  final VoidCallback? onPressed;

  @override
  State<CatchFloatingAction> createState() => _CatchFloatingActionState();
}

class _CatchFloatingActionState extends State<CatchFloatingAction> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    if (onPressed == null) return const SizedBox.shrink();
    final t = CatchTokens.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      label: widget.label,
      onTap: onPressed,
      excludeSemantics: true,
      child: CatchPaintSurface(
        radius: CatchRadius.pill,
        backgroundColor: t.ink,
        boxShadow: _focused
            ? CatchElevation.focusRing(t)
            : CatchElevation.float(Theme.of(context).brightness),
        onTap: onPressed,
        onFocusChange: (focused) => setState(() => _focused = focused),
        padding: const EdgeInsets.symmetric(
          horizontal: CatchSpacing.s5,
          vertical: CatchSpacing.s2,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight:
                CatchPlatformTokens.minimumInteractiveExtent -
                CatchSpacing.s2 * 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CatchSpacing.s2,
            children: [
              Icon(widget.icon, size: CatchIconSize.md, color: t.surface),
              Flexible(
                child: Text(
                  widget.label,
                  style: CatchTextStyles.buttonMd(context, color: t.surface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
