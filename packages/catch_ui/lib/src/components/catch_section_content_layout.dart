// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/primitives/catch_row_lines.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Sets a section's content one step under its heading.
///
/// A row brings its own clear space above its text, so it starts right under
/// the heading; anything else (a box, a paragraph, a map) gets [gap]. Every
/// heading then sits as close to what it names, whatever that is.
class CatchSectionContentLayout extends SingleChildRenderObjectWidget {
  const CatchSectionContentLayout({
    super.key,
    required this.gap,
    required Widget super.child,
  });

  final double gap;

  @override
  RenderCatchSectionContent createRenderObject(BuildContext context) =>
      RenderCatchSectionContent(gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchSectionContent renderObject,
  ) => renderObject.gap = gap;
}

class RenderCatchSectionContent extends RenderShiftedBox {
  RenderCatchSectionContent(this._gap) : super(null);

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    final text = RenderCatchRowText.firstIn(child, outsideBoxes: true);
    // Every row leaves at least a compact row's space above its text.
    final top = text == null
        ? 0.0
        : text.localToGlobal(Offset.zero, ancestor: child).dy;
    final above = top >= CatchSpacing.micro10 ? 0.0 : _gap;
    (child.parentData! as BoxParentData).offset = Offset(0, above);
    size = constraints.constrain(
      Size(child.size.width, child.size.height + above),
    );
  }
}

/// The line between two rows of a section. It starts where their text starts:
/// at the nearer of the two when they differ, and at the edge beside a row
/// that marks no text.
///
/// It reads the rows it sits between in the same column, whatever feature
/// widgets wrap them, so no row has to say how wide its picture is.
class CatchRowDividerLayout extends SingleChildRenderObjectWidget {
  /// Starts the line where the text of the rows beside it starts.
  const CatchRowDividerLayout({required Widget super.child, super.key})
    : _alignsToText = true;

  /// Leaves the line where [child] draws it.
  const CatchRowDividerLayout.asDrawn({required Widget super.child, super.key})
    : _alignsToText = false;

  final bool _alignsToText;

  @override
  RenderCatchRowDivider createRenderObject(BuildContext context) =>
      RenderCatchRowDivider(
        Directionality.of(context),
        alignsToText: _alignsToText,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchRowDivider renderObject,
  ) => renderObject
    ..textDirection = Directionality.of(context)
    ..alignsToText = _alignsToText;
}

class RenderCatchRowDivider extends RenderProxyBox {
  RenderCatchRowDivider(this._textDirection, {this._alignsToText = true});

  bool _alignsToText;
  set alignsToText(bool value) {
    if (_alignsToText == value) return;
    _alignsToText = value;
    markNeedsPaint();
  }

  CatchRowLines? _lines;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lines = CatchRowLines.around(this)?..addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _lines?.removeListener(markNeedsPaint);
    _lines = null;
    super.detach();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  /// How far in from the row's start edge the line begins.
  double get inset {
    if (!_alignsToText) return 0;
    final data = parentData;
    if (data is! ContainerBoxParentData<RenderBox>) return 0;
    final before = data.previousSibling;
    final after = data.nextSibling;
    if (before == null) return 0;
    final start = after == null
        ? _textStart(before)
        : math.min(_textStart(before), _textStart(after));
    // Past half the row the text is a column of its own, not a lead's.
    return start > size.width / 2 ? 0 : start;
  }

  double _textStart(RenderBox row) {
    final text = RenderCatchRowText.firstIn(row);
    if (text == null) return 0;
    final left = text.localToGlobal(Offset.zero, ancestor: row).dx;
    return math.max(
      0,
      _textDirection == TextDirection.ltr
          ? left
          : row.size.width - left - text.size.width,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Beside a lit row the line is part of the row's band, from side to side.
    if (_lines?.bandOver(this) case final band?) {
      layer = null;
      final covered =
          band.rect.top <= 0.01 && band.rect.bottom >= size.height - 0.01;
      if (band.fill case final fill? when !covered) {
        context.canvas.drawRect(
          Rect.fromLTRB(
            band.rect.left,
            0,
            band.rect.right,
            size.height,
          ).shift(offset),
          Paint()..color = fill,
        );
      }
      return;
    }
    final start = inset;
    if (start == 0) return super.paint(context, offset);
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTWH(
        _textDirection == TextDirection.ltr ? start : 0,
        0,
        size.width - start,
        size.height,
      ),
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
  }
}
