// catch_ui: internal

import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What a `CatchMetricTile` holds: its label, its number and the note under
/// it, from the top. A `CatchMetricSection` gives the labels of one line the
/// same room, so that their numbers stand level.
class CatchMetricLayout extends MultiChildRenderObjectWidget {
  CatchMetricLayout({
    super.key,
    required Widget label,
    required Widget value,
    Widget? note,
  }) : super(children: [label, value, ?note]);

  @override
  RenderCatchMetricLayout createRenderObject(BuildContext context) =>
      RenderCatchMetricLayout(textDirection: Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchMetricLayout renderObject,
  ) => renderObject.textDirection = Directionality.of(context);
}

class CatchMetricLayoutParentData extends ContainerBoxParentData<RenderBox> {}

class RenderCatchMetricLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, CatchMetricLayoutParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          CatchMetricLayoutParentData
        > {
  RenderCatchMetricLayout({required this._textDirection});

  static const double _gap = CatchSpacing.micro6;

  /// The stat in [tile]; null where it draws something else.
  static RenderCatchMetricLayout? within(RenderObject tile) {
    if (tile is RenderCatchMetricLayout) return tile;
    RenderCatchMetricLayout? found;
    tile.visitChildren((child) => found ??= within(child));
    return found;
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// The room the label takes at least: the tallest label of its line.
  double _labelRoom = 0;
  double get labelRoom => _labelRoom;
  set labelRoom(double value) {
    if (_labelRoom == value) return;
    _labelRoom = value;
    markNeedsLayout();
  }

  /// How tall the label was when last laid out.
  double get labelHeight => _labelHeight;
  double _labelHeight = 0;

  double dryLabelHeight(double width) =>
      firstChild!.getDryLayout(BoxConstraints(maxWidth: width)).height;

  /// How tall the stat is at [width] with [labelRoom] over its number.
  double dryHeight(double width, {required double labelRoom}) => _heightAt(
    (child) => child.getDryLayout(BoxConstraints(maxWidth: width)).height,
    labelRoom,
  );

  double _heightAt(double Function(RenderBox child) measure, double room) {
    final [label, ...rest] = getChildrenAsList();
    return rest.fold(
      math.max(measure(label), room),
      (height, child) => height + _gap + measure(child),
    );
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! CatchMetricLayoutParentData) {
      child.parentData = CatchMetricLayoutParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .map((child) => child.getMinIntrinsicWidth(double.infinity))
      .fold(0, math.max);

  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList()
      .map((child) => child.getMaxIntrinsicWidth(double.infinity))
      .fold(0, math.max);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightAt((child) => child.getMinIntrinsicHeight(width), 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightAt((child) => child.getMaxIntrinsicHeight(width), 0);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    final width = getChildrenAsList()
        .map((child) => child.getDryLayout(loose).width)
        .fold<double>(0, math.max);
    return constraints.constrain(
      Size(width, dryHeight(constraints.maxWidth, labelRoom: _labelRoom)),
    );
  }

  @override
  void performLayout() {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    final children = getChildrenAsList();
    var width = 0.0;
    for (final child in children) {
      child.layout(loose, parentUsesSize: true);
      width = math.max(width, child.size.width);
    }
    _labelHeight = children.first.size.height;
    size = constraints.constrain(
      Size(width, _heightAt((child) => child.size.height, _labelRoom)),
    );
    var top = 0.0;
    for (final (index, child) in children.indexed) {
      (child.parentData! as CatchMetricLayoutParentData).offset = Offset(
        _textDirection == TextDirection.ltr ? 0 : size.width - child.size.width,
        top,
      );
      top +=
          (index == 0
              ? math.max(child.size.height, _labelRoom)
              : child.size.height) +
          _gap;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
