// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The sections of a page or a sheet, one under the other, at the page's
/// rhythm: 28 apart on a phone or in a narrow pane, and 40 where there is more
/// room. A `CatchStack` with the section gap lays its column out here too.
///
/// A section that draws nothing, such as a feature widget with nothing to
/// show, leaves no gap behind, so a caller never has to know.
class CatchSectionsLayout extends MultiChildRenderObjectWidget {
  const CatchSectionsLayout({super.key, required super.children})
    : _compact = false;

  /// One column of a wide page, as narrow as a phone and spaced as one.
  const CatchSectionsLayout.column({super.key, required super.children})
    : _compact = true;

  final bool _compact;

  double _gapOf(BuildContext context) =>
      _compact || CatchRootScope.paneClassOf(context) == CatchWindowSize.compact
      ? GeneratedCatchLayoutTokens.sectionGapCompact
      : GeneratedCatchLayoutTokens.sectionGapWide;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSections(_gapOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSections).gap = _gapOf(context);
}

class _SectionsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSections extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SectionsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SectionsParentData> {
  _RenderSections(this._gap);

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SectionsParentData) {
      child.parentData = _SectionsParentData();
    }
  }

  double _stack(double Function(RenderBox section, double top) place) {
    var height = 0.0;
    for (final section in getChildrenAsList()) {
      final top = height == 0 ? 0.0 : height + _gap;
      final extent = place(section, top);
      if (extent > 0) height = top + extent;
    }
    return height;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _stack((section, _) => section.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _stack((section, _) => section.getMaxIntrinsicHeight(width));

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .map((section) => section.getMinIntrinsicWidth(double.infinity))
      .fold(0, math.max);

  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList()
      .map((section) => section.getMaxIntrinsicWidth(double.infinity))
      .fold(0, math.max);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(
      Size(
        constraints.maxWidth,
        _stack((section, _) => section.getDryLayout(width).height),
      ),
    );
  }

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'Sections fill the page’s width.');
    final width = BoxConstraints.tightFor(width: constraints.maxWidth);
    final height = _stack((section, top) {
      section.layout(width, parentUsesSize: true);
      (section.parentData! as _SectionsParentData).offset = Offset(0, top);
      return section.size.height;
    });
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
