// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The tap target of a control that isn't a row: a photo, a tile, a round
/// button. Rows use `CatchRowPressSurface`.
///
/// It is the only place outside a control with its own pressed look that may
/// hold an [InkWell]. The tint is painted over the child, so a filled child
/// can't hide it, in the shape the caller gives, at the system's pressed and
/// hover strengths, and with no ripple.
class CatchPressSurface extends StatefulWidget {
  const CatchPressSurface({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.onFocusChange,
    this.shape = const RoundedRectangleBorder(),
    this.focusRing,
    this.excludeFromSemantics = false,
  });

  static const overlayKey = ValueKey<String>('catch-press-overlay');

  final Widget child;

  /// Null leaves the child as it is, with no feedback.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onFocusChange;

  /// The outline of what is pressed.
  final OutlinedBorder shape;

  /// The ring the keyboard's focus draws inside [shape], in a colour that
  /// reads on the child. Null where the control marks its focus itself.
  final Color? focusRing;
  final bool excludeFromSemantics;

  @override
  State<CatchPressSurface> createState() => _CatchPressSurfaceState();
}

class _CatchPressSurfaceState extends State<CatchPressSurface> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  void didUpdateWidget(CatchPressSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An InkWell that is switched off mid-press reports no end to it.
    if (!_enabled) _pressed = _hovered = _focused = false;
  }

  @override
  Widget build(BuildContext context) {
    final ink = CatchTokens.of(context).ink;
    final keyboard =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final ring = _focused && keyboard ? widget.focusRing : null;
    final overlay = _pressed
        ? ink.withValues(alpha: CatchOpacity.controlOverlayPressed)
        : _hovered || _focused && keyboard
        ? ink.withValues(alpha: CatchOpacity.controlOverlayHover)
        : Colors.transparent;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        excludeFromSemantics: widget.excludeFromSemantics,
        customBorder: widget.shape,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        // Switched off mid-press, the InkWell reports the end while it builds.
        onHighlightChanged: (pressed) {
          if (_pressed != pressed) setState(() => _pressed = pressed);
        },
        onHover: (hovered) => setState(() => _hovered = hovered),
        onFocusChange: (focused) {
          setState(() => _focused = focused);
          widget.onFocusChange?.call(focused);
        },
        child: DecoratedBox(
          key: CatchPressSurface.overlayKey,
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            color: overlay,
            shape: ring == null
                ? widget.shape
                : widget.shape.copyWith(
                    side: BorderSide(color: ring, width: CatchStroke.focusRing),
                  ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
