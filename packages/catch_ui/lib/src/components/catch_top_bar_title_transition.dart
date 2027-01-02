// catch_ui: internal
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A bar title that stands large at the top of the page and shrinks to the
/// bar's size as the page scrolls.
///
/// It lays out at the bar's size and paints up to [largeScale] times that from
/// its start, so the row, its actions and the page under it never move. A title
/// with less room beside it grows only as far as it fits.
class CatchTopBarTitleTransition extends SingleChildRenderObjectWidget {
  const CatchTopBarTitleTransition({
    super.key,
    required this.collapse,
    required this.largeScale,
    required Widget super.child,
  });

  final CatchScreenCollapse collapse;
  final double largeScale;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLargeTitle(collapse, largeScale, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLargeTitle)
      ..collapse = collapse
      ..largeScale = largeScale
      ..textDirection = Directionality.of(context);
  }
}

class _RenderLargeTitle extends RenderProxyBox {
  _RenderLargeTitle(this._collapse, this._largeScale, this._textDirection);

  CatchScreenCollapse _collapse;
  set collapse(CatchScreenCollapse value) {
    if (value == _collapse) return;
    if (attached) {
      _unfollow();
      _follow(value);
    }
    _collapse = value;
    _moved();
  }

  double _largeScale;
  set largeScale(double value) {
    if (value == _largeScale) return;
    _largeScale = value;
    _moved();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _moved();
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow(_collapse);
  }

  @override
  void detach() {
    _unfollow();
    super.detach();
  }

  void _follow(CatchScreenCollapse collapse) {
    collapse
      ..addListener(_moved)
      ..headingChanged.addListener(_moved);
  }

  void _unfollow() {
    _collapse
      ..removeListener(_moved)
      ..headingChanged.removeListener(_moved);
  }

  Matrix4 get _transform {
    final width = size.width;
    final room = constraints.maxWidth;
    final fits = width == 0 || !room.isFinite ? _largeScale : room / width;
    final large = math.max(1.0, math.min(_largeScale, fits));
    // Beside a heading of the page's own the bar's title is only ever small.
    final scale = _collapse.headed
        ? 1.0
        : lerpDouble(large, 1, _collapse.title)!;
    final x = _textDirection == TextDirection.ltr ? 0.0 : width;
    final y = size.height / 2;
    return Matrix4.identity()
      ..translateByDouble(x, y, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-x, -y, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.multiply(_transform);
}

/// A line beside a large title, standing [away] from it until the title is
/// small: the context line above it, the status line under it.
class CatchTopBarLineTransition extends StatelessWidget {
  const CatchTopBarLineTransition({
    super.key,
    required this.collapse,
    required this.away,
    required this.child,
  });

  final CatchScreenCollapse collapse;

  /// Negative is up.
  final double away;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: collapse,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, collapse.headed ? 0 : away * (1 - collapse.title)),
      child: child,
    ),
    child: child,
  );
}

/// The bar's titles, which on a page with a heading of its own
/// ([CatchScreenTitleMarker], such as a title card's) rise into place as that
/// heading goes under the bar; until then nothing shows or is read. On any
/// other page they are simply there.
///
/// It asks as it paints, so a page never has to say that it has a heading.
class CatchTopBarRevealTransition extends SingleChildRenderObjectWidget {
  const CatchTopBarRevealTransition({
    super.key,
    required this.collapse,
    required Widget super.child,
  });

  final CatchScreenCollapse collapse;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTitleReveal(collapse);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderTitleReveal).collapse = collapse;
  }
}

class _RenderTitleReveal extends RenderProxyBox {
  _RenderTitleReveal(this._collapse);

  CatchScreenCollapse _collapse;
  set collapse(CatchScreenCollapse value) {
    if (value == _collapse) return;
    if (attached) {
      _unfollow();
      _follow(value);
    }
    _collapse = value;
    _moved();
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow(_collapse);
  }

  @override
  void detach() {
    _unfollow();
    super.detach();
  }

  void _follow(CatchScreenCollapse collapse) {
    collapse
      ..addListener(_moved)
      ..headingChanged.addListener(_moved);
  }

  void _unfollow() {
    _collapse
      ..removeListener(_moved)
      ..headingChanged.removeListener(_moved);
  }

  double get _shown => _collapse.reveal;

  Offset get _rise =>
      Offset(0, CatchTopBarTokens.titleRevealRise * (1 - _shown));

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown;
    if (child == null || shown == 0) {
      layer = null;
      return;
    }
    if (shown == 1) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushOpacity(
      offset + _rise,
      (shown * 255).round(),
      super.paint,
      oldLayer: layer as OpacityLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, _rise.dy, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shown == 1 && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shown == 1) super.visitChildrenForSemantics(visitor);
  }
}

/// The ground of a bar the page scrolls under: nothing at the top of the page,
/// then a see-through, blurred strip of the page's own ground with a hairline.
/// With high contrast the strip is solid.
class CatchTopBarSurface extends StatelessWidget {
  const CatchTopBarSurface({super.key, required this.collapse});

  final CatchScreenCollapse collapse;

  @override
  Widget build(BuildContext context) {
    final tokens = CatchTokens.of(context);
    final solid = MediaQuery.highContrastOf(context);
    return ListenableBuilder(
      listenable: collapse,
      builder: (context, _) {
        final shown = collapse.ground;
        if (shown == 0) return const SizedBox.expand();
        final fill = DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.ground.withValues(
              alpha: solid ? 1 : CatchTopBarTokens.glassFill * shown,
            ),
            border: Border(
              bottom: BorderSide(
                color: tokens.line.withValues(alpha: tokens.line.a * shown),
              ),
            ),
          ),
          child: const SizedBox.expand(),
        );
        if (solid) return fill;
        final sigma = CatchTopBarTokens.glassBlurSigma * shown;
        return ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: fill,
          ),
        );
      },
    );
  }
}
