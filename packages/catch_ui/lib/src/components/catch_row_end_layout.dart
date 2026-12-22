// catch_ui: internal
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The parts [CatchRowEndLayout] places.
enum CatchRowEndLayoutSlot { lead, text, end }

/// Places a list row's leading part, its text and the thing at its end.
///
/// The end sits beside the text while it leaves the text at least half the
/// width, or while [singleLineWidth] says the text still fits on one line.
/// Otherwise it drops under the text and starts where the text starts, so an
/// end never squeezes the row's text into an ellipsis.
class CatchRowEndLayout
    extends
        SlottedMultiChildRenderObjectWidget<CatchRowEndLayoutSlot, RenderBox> {
  const CatchRowEndLayout({
    super.key,
    required this.text,
    required this.padding,
    required this.leadGap,
    required this.endGap,
    required this.stackGap,
    this.lead,
    this.end,
    this.centerLead = false,
    this.alignEndToTop = false,
    this.singleLineWidth,
    this.endSlack = 0,
  });

  final Widget? lead;
  final Widget text;
  final Widget? end;

  /// Space above and below the row's parts.
  final double padding;
  final double leadGap;
  final double endGap;

  /// Space between the text and an end that dropped under it.
  final double stackGap;

  /// Centers the lead against the text instead of meeting its top.
  final bool centerLead;

  /// Meets the text's top, for a row of long copy.
  final bool alignEndToTop;

  /// The width the text needs on one line, when it is a single line.
  final double? singleLineWidth;

  /// The clear part of the end's tap target above and below its paint. A
  /// target with slack may run into the row's [padding].
  final double endSlack;

  @override
  Iterable<CatchRowEndLayoutSlot> get slots => CatchRowEndLayoutSlot.values;

  @override
  Widget? childForSlot(CatchRowEndLayoutSlot slot) => switch (slot) {
    CatchRowEndLayoutSlot.lead => lead,
    CatchRowEndLayoutSlot.text => text,
    CatchRowEndLayoutSlot.end => end,
  };

  @override
  RenderCatchRowEndLayout createRenderObject(BuildContext context) =>
      RenderCatchRowEndLayout(
        spec: this,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchRowEndLayout renderObject,
  ) {
    renderObject
      ..spec = this
      ..textDirection = Directionality.of(context);
  }
}

class RenderCatchRowEndLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<CatchRowEndLayoutSlot, RenderBox> {
  RenderCatchRowEndLayout({required this._spec, required this._textDirection});

  CatchRowEndLayout _spec;
  set spec(CatchRowEndLayout value) {
    final old = _spec;
    _spec = value;
    if (old.padding != value.padding ||
        old.leadGap != value.leadGap ||
        old.endGap != value.endGap ||
        old.stackGap != value.stackGap ||
        old.centerLead != value.centerLead ||
        old.alignEndToTop != value.alignEndToTop ||
        old.singleLineWidth != value.singleLineWidth ||
        old.endSlack != value.endSlack) {
      markNeedsLayout();
    }
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Whether the end dropped under the text in the last layout.
  bool get endIsBelow => _endIsBelow;
  bool _endIsBelow = false;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final pad = _spec.padding;
    final lead = childForSlot(CatchRowEndLayoutSlot.lead);
    final text = childForSlot(CatchRowEndLayoutSlot.text)!;
    final end = childForSlot(CatchRowEndLayoutSlot.end);

    lead?.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    final textStart = lead == null ? 0.0 : lead.size.width + _spec.leadGap;
    final available = math.max(0.0, width - textStart);

    end?.layout(BoxConstraints(maxWidth: available), parentUsesSize: true);
    final endSize = end?.size ?? Size.zero;
    final oneLine = _spec.singleLineWidth;
    _endIsBelow =
        end != null &&
        endSize.width > available / 2 &&
        (oneLine == null || oneLine + _spec.endGap + endSize.width > available);
    final beside = end != null && !_endIsBelow;
    final textWidth = beside
        ? math.max(0.0, available - _spec.endGap - endSize.width)
        : available;
    text.layout(
      BoxConstraints.tightFor(width: textWidth),
      parentUsesSize: true,
    );

    final leadHeight = lead?.size.height ?? 0;
    final contentHeight = math.max(leadHeight, text.size.height);
    final slack = _spec.endSlack;
    var height = contentHeight + pad * 2;
    if (beside) {
      height = math.max(height, endSize.height + (slack > 0 ? 0 : pad * 2));
    }
    final contentTop = _endIsBelow ? pad : (height - contentHeight) / 2;
    final endTop = _endIsBelow
        ? pad + text.size.height + math.max(0, _spec.stackGap - slack)
        : _spec.alignEndToTop
        ? contentTop
        : (height - endSize.height) / 2;
    if (_endIsBelow) {
      height = math.max(
        height,
        endTop + endSize.height + math.max(0, pad - slack),
      );
    }
    size = constraints.constrain(Size(width, height));

    void place(RenderBox child, double start, double top) {
      (child.parentData! as BoxParentData).offset = Offset(
        _textDirection == TextDirection.ltr
            ? start
            : width - start - child.size.width,
        top,
      );
    }

    final center = _spec.centerLead;
    if (lead != null) {
      place(
        lead,
        0,
        contentTop + (center ? (contentHeight - leadHeight) / 2 : 0),
      );
    }
    place(
      text,
      textStart,
      contentTop + (center ? (contentHeight - text.size.height) / 2 : 0),
    );
    if (end != null) {
      place(end, _endIsBelow ? textStart : width - endSize.width, endTop);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final parentData = child.parentData! as BoxParentData;
      final hit = result.addWithPaintOffset(
        offset: parentData.offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}
