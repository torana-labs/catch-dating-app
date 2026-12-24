// catch_ui: internal
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Places a list row's leading part, its text, the thing at its end and its
/// footer.
///
/// The end sits beside the text while it leaves the text at least half the
/// width, or while [singleLineWidth] says the text still fits on one line.
/// Otherwise it drops under the text and starts where the text starts, so an
/// end never squeezes the row's text into an ellipsis.
class CatchRowEndLayout extends MultiChildRenderObjectWidget {
  CatchRowEndLayout({
    super.key,
    required Widget body,
    required this.padding,
    required this.leadGap,
    required this.endGap,
    required this.stackGap,
    required this.footerGap,
    Widget? leading,
    Widget? trailing,
    Widget? footer,
    this.centerLead = false,
    this.alignEndToTop = false,
    this.singleLineWidth,
    this.endSlack = 0,
    this.endShare = 0.5,
  }) : hasLead = leading != null,
       hasEnd = trailing != null,
       hasFooter = footer != null,
       super(children: [?leading, body, ?trailing, ?footer]);

  final bool hasLead;
  final bool hasEnd;
  final bool hasFooter;

  /// Space above and below the row's parts.
  final double padding;
  final double leadGap;
  final double endGap;

  /// Space between the text and an end that dropped under it.
  final double stackGap;

  /// Space above a footer, which spans the row from the text's start.
  final double footerGap;

  /// Centers the lead against the text instead of meeting its top.
  final bool centerLead;

  /// Meets the text's top, for a row of long copy.
  final bool alignEndToTop;

  /// The width the text needs on one line, when it is a single line.
  final double? singleLineWidth;

  /// The clear part of the end's tap target above and below its paint. A
  /// target with slack may run into the row's [padding].
  final double endSlack;

  /// The share of the row beside the lead an end may take before it drops.
  final double endShare;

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

/// Where [RenderCatchRowEndLayout] put a child.
class RowEndLayoutParentData extends ContainerBoxParentData<RenderBox> {}

class RenderCatchRowEndLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, RowEndLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, RowEndLayoutParentData> {
  RenderCatchRowEndLayout({required this._spec, required this._textDirection});

  CatchRowEndLayout _spec;
  set spec(CatchRowEndLayout value) {
    final old = _spec;
    _spec = value;
    if (old.hasLead != value.hasLead ||
        old.hasEnd != value.hasEnd ||
        old.hasFooter != value.hasFooter ||
        old.footerGap != value.footerGap ||
        old.padding != value.padding ||
        old.leadGap != value.leadGap ||
        old.endGap != value.endGap ||
        old.stackGap != value.stackGap ||
        old.centerLead != value.centerLead ||
        old.alignEndToTop != value.alignEndToTop ||
        old.singleLineWidth != value.singleLineWidth ||
        old.endSlack != value.endSlack ||
        old.endShare != value.endShare) {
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
  void setupParentData(RenderBox child) {
    if (child.parentData is! RowEndLayoutParentData) {
      child.parentData = RowEndLayoutParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final pad = _spec.padding;
    final lead = _spec.hasLead ? firstChild : null;
    final footer = _spec.hasFooter ? lastChild : null;
    final end = !_spec.hasEnd
        ? null
        : footer == null
        ? lastChild
        : childBefore(footer);
    final text = lead == null ? firstChild! : childAfter(lead)!;

    lead?.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    final textStart = lead == null ? 0.0 : lead.size.width + _spec.leadGap;
    final available = math.max(0.0, width - textStart);

    end?.layout(BoxConstraints(maxWidth: available), parentUsesSize: true);
    final endSize = end?.size ?? Size.zero;
    final oneLine = _spec.singleLineWidth;
    _endIsBelow =
        end != null &&
        endSize.width > available * _spec.endShare &&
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
    var footerTop = 0.0;
    if (footer != null) {
      footer.layout(
        BoxConstraints.tightFor(width: available),
        parentUsesSize: true,
      );
      final endBottom = end == null ? 0.0 : endTop + endSize.height - slack;
      footerTop =
          math.max(contentTop + contentHeight, endBottom) + _spec.footerGap;
      height = footerTop + footer.size.height + pad;
    }
    size = constraints.constrain(Size(width, height));

    void place(RenderBox child, double start, double top) {
      (child.parentData! as RowEndLayoutParentData).offset = Offset(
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
    if (footer != null) place(footer, textStart, footerTop);
    if (end != null) {
      place(end, _endIsBelow ? textStart : width - endSize.width, endTop);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
