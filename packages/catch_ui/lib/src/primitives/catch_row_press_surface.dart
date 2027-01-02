// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_row_band_marker.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:catch_ui/src/primitives/catch_row_tap_layout.dart';
import 'package:material_ui/material_ui.dart';

/// Where a row's hover, pressed and selected band paints: how far it reaches
/// past each side of the row and its corners.
typedef CatchRowBand = ({EdgeInsets outsets, BorderRadius radius});

/// Resolves a row's band from where it is mounted and its laid-out width.
typedef CatchRowBandResolver =
    CatchRowBand Function(BuildContext context, double width);

/// What a [CatchRowPressSurface] adds to the semantics tree: a button, only
/// its focusable node, or nothing.
///
/// A caller that names the row itself keeps [focus]. A row whose text and end
/// are separate nodes takes [none].
enum CatchRowPressSurfaceMode { button, focus, none }

/// Full-row interaction layer for list and field rows.
///
/// The child owns its content padding, lanes, and dividers. This surface owns
/// only the hover/focus/pressed band, an optional selected tile and tap
/// semantics. Without a [bandBuilder] the band is the row's own rectangle: when rows
/// are stacked in a rounded section, the section owns the one outer clip so
/// only external-facing corners are round. A row that knows its geometry
/// passes [bandBuilder], and the pressed, hovered and selected states all paint
/// that one shape. The lines beside a lit row join its band
/// ([CatchRowLinesLayout]).
class CatchRowPressSurface extends StatefulWidget {
  const CatchRowPressSurface({
    super.key,
    required this.child,
    this.onTap,
    this.semantics = CatchRowPressSurfaceMode.button,
    this.expandToMaxWidth = true,
    this.bandBuilder,
    this.selectedColor,
  });

  /// The band's reach and corners; null paints the row's own rectangle.
  final CatchRowBandResolver? bandBuilder;

  /// Paints a selected tile in the band's shape under the row.
  final Color? selectedColor;

  static int? _shieldedPointer;

  /// Keeps a press from reaching the row it lands in: the `onPointerDown` of a
  /// [Listener] around a part with its own press, such as a row's action, even
  /// while that part is disabled.
  static void shieldPress(PointerDownEvent event) =>
      _shieldedPointer = event.pointer;

  static const overlayKey = ValueKey<String>('catch-row-press-overlay');

  final Widget child;
  final VoidCallback? onTap;
  final CatchRowPressSurfaceMode semantics;
  final bool expandToMaxWidth;

  @override
  State<CatchRowPressSurface> createState() => _CatchRowPressSurfaceState();
}

class _CatchRowPressSurfaceState extends State<CatchRowPressSurface> {
  bool _pressed = false;
  bool _hovered = false;
  bool _focused = false;
  final FocusNode _focusNode = FocusNode(debugLabel: 'CatchRowPressSurface');

  /// Whether the last press landed on a shielded part of the row.
  bool _pressIsShielded = false;

  bool get _enabled => widget.onTap != null;

  @override
  void initState() {
    super.initState();
    // Focus moving between the row and a button inside it changes only which
    // of the two holds it.
    _focusNode.addListener(_onFocusMoved);
  }

  @override
  void didUpdateWidget(CatchRowPressSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A row that stops taking taps under a finger or a mouse hears no end.
    if (!_enabled) _pressed = _hovered = _focused = false;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusMoved() => setState(() {});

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
        Widget bandLayer(Widget layer) => Positioned(
          left: -band.outsets.left,
          right: -band.outsets.right,
          // A band can stand in from the row's top and bottom, never reach past.
          top: math.max(0, -band.outsets.top),
          bottom: math.max(0, -band.outsets.bottom),
          child: IgnorePointer(child: layer),
        );
        final selected = widget.selectedColor;
        final overlay = _overlayColor(CatchTokens.of(context));
        final stack = Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            if (selected != null)
              bandLayer(
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected,
                    borderRadius: band.radius,
                  ),
                ),
              ),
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
              CatchRowBandMarker(
                lit: selected != null || overlay != Colors.transparent,
                fill: band.radius != BorderRadius.zero
                    ? null
                    : selected == null
                    ? overlay
                    : Color.alphaBlend(overlay, selected),
                child: DecoratedBox(
                  key: CatchRowPressSurface.overlayKey,
                  decoration: BoxDecoration(
                    color: overlay,
                    borderRadius: band.radius,
                  ),
                ),
              ),
            ),
          ],
        );
        if (!_enabled) return stack;

        return CatchRowTapMarker(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => _setHovered(true),
            onExit: (_) => _setHovered(false),
            child: FocusableActionDetector(
              focusNode: _focusNode,
              mouseCursor: SystemMouseCursors.click,
              onShowFocusHighlight: _setFocused,
              includeFocusSemantics:
                  widget.semantics != CatchRowPressSurfaceMode.none,
              actions: <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    widget.onTap?.call();
                    return null;
                  },
                ),
              },
              child: Listener(
                // A shield inside the row hears the pointer first.
                onPointerDown: (event) => _pressIsShielded =
                    event.pointer == CatchRowPressSurface._shieldedPointer,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // The row's own words carry the press then.
                  excludeFromSemantics:
                      widget.semantics == CatchRowPressSurfaceMode.none,
                  onTap: () {
                    if (!_pressIsShielded) widget.onTap?.call();
                  },
                  onTapDown: (_) => _setPressed(!_pressIsShielded),
                  onTapUp: (_) => _setPressed(false),
                  onTapCancel: () => _setPressed(false),
                  child: stack,
                ),
              ),
            ),
          ),
        );
      },
    );

    if (widget.semantics != CatchRowPressSurfaceMode.button || !_enabled) {
      return surface;
    }
    return Semantics(button: true, child: surface);
  }

  Color _overlayColor(CatchTokens t) {
    if (_pressed) {
      return t.ink.withValues(alpha: CatchOpacity.controlOverlayPressed);
    }
    if (_hovered || _focused && _focusNode.hasPrimaryFocus) {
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
