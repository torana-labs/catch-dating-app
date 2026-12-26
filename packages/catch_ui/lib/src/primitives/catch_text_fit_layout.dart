import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shrinks enlarged text until its longest word fits the width it is given,
/// so no word is cut in two. Never below [fontSize], its usual size.
///
/// A render object rather than a `LayoutBuilder`, so the text still answers
/// a parent that asks for its natural size (`IntrinsicHeight`, a table).
class CatchTextFitLayout extends SingleChildRenderObjectWidget {
  const CatchTextFitLayout({
    super.key,
    required this.textScaler,
    required this.fontSize,
    required Text super.child,
  });

  final TextScaler textScaler;
  final double fontSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTextFit(textScaler, fontSize);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderTextFit).update(textScaler, fontSize);
}

class _RenderTextFit extends RenderProxyBox {
  _RenderTextFit(this._scaler, this._fontSize);

  TextScaler _scaler;
  double _fontSize;

  void update(TextScaler scaler, double fontSize) {
    if (scaler == _scaler && fontSize == _fontSize) return;
    _scaler = scaler;
    _fontSize = fontSize;
    markNeedsLayout();
  }

  /// The text itself, under any semantics or selection wrapper.
  RenderParagraph? get _paragraph {
    RenderObject? node = child;
    while (node != null && node is! RenderParagraph) {
      RenderObject? next;
      node.visitChildren((child) => next = child);
      node = next;
    }
    return node as RenderParagraph?;
  }

  TextScaler _scalerFor(RenderParagraph paragraph, double maxWidth) {
    final full = _scaler.scale(_fontSize) / _fontSize;
    if (full <= 1 || !maxWidth.isFinite) return _scaler;
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      locale: paragraph.locale,
    );
    // Letter spacing does not scale, so one step can fall just short.
    var scale = full;
    for (var step = 0; step < 4 && scale > 1; step += 1) {
      painter
        ..textScaler = TextScaler.linear(scale)
        ..layout();
      final word = painter.minIntrinsicWidth;
      if (word <= maxWidth) break;
      scale = math.max(1, scale * maxWidth / word * 0.99);
    }
    painter.dispose();
    return scale == full ? _scaler : TextScaler.linear(scale);
  }

  /// Measures the text as [performLayout] would draw it, without touching it.
  T _measure<T>(BoxConstraints constraints, T Function(TextPainter) read) {
    final paragraph = _paragraph!;
    final painter = TextPainter(
      text: paragraph.text,
      textAlign: paragraph.textAlign,
      textDirection: paragraph.textDirection,
      textScaler: _scalerFor(paragraph, constraints.maxWidth),
      maxLines: paragraph.maxLines,
      ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      locale: paragraph.locale,
      strutStyle: paragraph.strutStyle,
      textWidthBasis: paragraph.textWidthBasis,
      textHeightBehavior: paragraph.textHeightBehavior,
    )..layout(minWidth: constraints.minWidth, maxWidth: constraints.maxWidth);
    final result = read(painter);
    painter.dispose();
    return result;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _measure(BoxConstraints(maxWidth: width), (painter) => painter.height);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints, (painter) => constraints.constrain(painter.size));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => _measure(
    constraints,
    (painter) => painter.computeDistanceToActualBaseline(baseline),
  );

  @override
  void performLayout() {
    final paragraph = _paragraph;
    if (paragraph != null) {
      final scaler = _scalerFor(paragraph, constraints.maxWidth);
      if (paragraph.textScaler != scaler) {
        invokeLayoutCallback<BoxConstraints>(
          (_) => paragraph.textScaler = scaler,
        );
      }
    }
    super.performLayout();
  }
}
