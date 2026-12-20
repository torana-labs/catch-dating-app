// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Where a row's hover, pressed and selected band paints: how far it reaches
/// past each side of the row and its corners.
typedef CatchRowBand = ({EdgeInsets outsets, BorderRadius radius});

/// Resolves a row's band from where it is mounted and its laid-out width.
typedef CatchRowBandResolver =
    CatchRowBand Function(BuildContext context, double width);

/// Full-row interaction layer for list and field rows.
///
/// The child owns its content padding, lanes, and dividers. This surface owns
/// only the hover/focus/pressed band, an optional selected tile and tap
/// semantics. Without a [bandBuilder] the band is the row's own rectangle: when rows
/// are stacked in a rounded section, the section owns the one outer clip so
/// only external-facing corners are round. A row that knows its geometry
/// passes [bandBuilder], and the pressed, hovered and selected states all paint
/// that one shape.
class CatchRowPressSurface extends StatefulWidget {
  const CatchRowPressSurface({
    super.key,
    required this.child,
    this.onTap,
    this.semanticButton = true,
    this.expandToMaxWidth = true,
    this.bandBuilder,
    this.selectedColor,
  });

  /// The band's reach and corners; null paints the row's own rectangle.
  final CatchRowBandResolver? bandBuilder;

  /// Paints a selected tile in the band's shape under the row.
  final Color? selectedColor;

  static const overlayKey = ValueKey<String>('catch-row-press-overlay');

  final Widget child;
  final VoidCallback? onTap;
  final bool semanticButton;
  final bool expandToMaxWidth;

  @override
  State<CatchRowPressSurface> createState() => _CatchRowPressSurfaceState();
}

class _CatchRowPressSurfaceState extends State<CatchRowPressSurface> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final surface = LayoutBuilder(
      builder: (context, constraints) {
        final child = widget.expandToMaxWidth && constraints.hasBoundedWidth
            ? SizedBox(width: constraints.maxWidth, child: widget.child)
            : widget.child;

        final band =
            widget.bandBuilder?.call(context, constraints.maxWidth) ??
            (outsets: EdgeInsets.zero, radius: BorderRadius.zero);
        Widget bandLayer({required Key? key, required Color color}) =>
            Positioned(
              left: -band.outsets.left,
              right: -band.outsets.right,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: key,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: band.radius,
                  ),
                ),
              ),
            );
        final stack = Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            if (widget.selectedColor case final selected?)
              bandLayer(key: null, color: selected),
            if (_enabled)
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: CatchPlatformTokens.minimumInteractiveExtent,
                  minWidth: CatchPlatformTokens.minimumInteractiveExtent,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  widthFactor: 1,
                  child: child,
                ),
              )
            else
              child,
            bandLayer(
              key: CatchRowPressSurface.overlayKey,
              color: _overlayColor(CatchTokens.of(context)),
            ),
          ],
        );
        if (!_enabled) return stack;

        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: FocusableActionDetector(
            mouseCursor: SystemMouseCursors.click,
            onShowFocusHighlight: _setFocused,
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onTap?.call();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              child: stack,
            ),
          ),
        );
      },
    );

    if (!widget.semanticButton || !_enabled) return surface;
    return Semantics(button: true, child: surface);
  }

  Color _overlayColor(CatchTokens t) {
    if (_pressed) {
      return t.ink.withValues(alpha: CatchOpacity.controlOverlayPressed);
    }
    if (_hovered || _focused) {
      return t.ink.withValues(alpha: CatchOpacity.controlOverlayHover);
    }
    return Colors.transparent;
  }

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  void _setHovered(bool hovered) {
    if (_hovered == hovered) return;
    setState(() => _hovered = hovered);
  }

  void _setFocused(bool focused) {
    if (_focused == focused) return;
    setState(() => _focused = focused);
  }
}
