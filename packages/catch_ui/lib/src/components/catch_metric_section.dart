import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_metric_layout.dart';
import 'package:catch_ui/src/components/catch_metric_tile.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The numbers of a page or a section, as [CatchMetricTile]s in equal shares.
///
/// It sets how many stand on a line: up to three on a phone, more where they
/// have room, and never one alone. Four make two lines of two, five make two
/// and three. The tiles of a line are the same height, and their numbers stand
/// level, also where one label takes two lines or only one tile has a note.
///
/// Where three would leave one alone, and on a phone at large text, each tile
/// takes a line. In a wide window large text asks for wider tiles.
///
/// The inner boxes of a card pad less than the tiles of a page, so they stand
/// closer and three still share the line on the narrowest phone.
class CatchMetricSection extends MultiChildRenderObjectWidget {
  /// Takes [CatchMetricTile]s, or feature tiles that draw one.
  const CatchMetricSection({super.key, required super.children}) : least = null;

  /// As many on a line as [least] wide fit, up to four: a `CatchMetricPicker`,
  /// which measures what it holds.
  const CatchMetricSection.fitting({
    super.key,
    required double this.least,
    required super.children,
  });

  /// The narrowest a tile may be; null takes what a label and a short number
  /// need.
  final double? least;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMetricSection(
    stacked: _stacked(context),
    scale: _scale(context),
    inner: least != null || CatchMetricTile.isInner(context),
    fits: least,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMetricSection)
        ..stacked = _stacked(context)
        ..scale = _scale(context)
        ..inner = least != null || CatchMetricTile.isInner(context)
        ..fits = least
        ..textDirection = Directionality.of(context);

  bool _stacked(BuildContext context) =>
      _scale(context) > 1 &&
      CatchRootScope.paneClassOf(context) == CatchWindowSize.compact;

  /// How much wider each tile must be than at the usual text size. From 1.6 a
  /// share of a phone's line cuts words in half.
  double _scale(BuildContext context) {
    if (least != null) return 1;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return scale >= 1.6 ? scale : 1;
  }
}

class _MetricParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderMetricSection extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MetricParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MetricParentData> {
  _RenderMetricSection({
    required this._stacked,
    required this._scale,
    required this._inner,
    required this._fits,
    required this._textDirection,
  });

  double get _gap => _inner ? CatchSpacing.s2 : CatchSpacing.s3;

  /// The narrowest tile that still holds a label and a short number.
  double get _least => _fits ?? (_inner ? 84 : 96) * _scale;

  /// What each needs before more than three share a line.
  double get _roomy => 160 * _scale;

  bool _stacked;
  set stacked(bool value) {
    if (_stacked == value) return;
    _stacked = value;
    markNeedsLayout();
  }

  double _scale;
  set scale(double value) {
    if (_scale == value) return;
    _scale = value;
    markNeedsLayout();
  }

  bool _inner;
  set inner(bool value) {
    if (_inner == value) return;
    _inner = value;
    markNeedsLayout();
  }

  double? _fits;
  set fits(double? value) {
    if (_fits == value) return;
    _fits = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MetricParentData) {
      child.parentData = _MetricParentData();
    }
  }

  /// How many tiles each line holds: as few lines as fit, their counts at most
  /// one apart, the shorter ones first.
  List<int> _lines(double width) {
    if (childCount == 0) return const [];
    int fitting(double tile) => (width + _gap) ~/ (tile + _gap);
    final perLine = _stacked
        ? 1
        : math.max(
            fitting(_least).clamp(1, _fits == null ? 3 : 4),
            fitting(_roomy),
          );
    final lines = (childCount / perLine).ceil();
    final fewest = childCount ~/ lines;
    if (fewest == 1) {
      return lines == 1 ? const [1] : List.filled(childCount, 1);
    }
    final longer = childCount % lines;
    return [
      for (var line = 0; line < lines; line += 1)
        line < lines - longer ? fewest : fewest + 1,
    ];
  }

  /// The height of the tiles laid out at [width], each line as tall as the
  /// tallest [measure] on it.
  double _heightAt(
    double width,
    double Function(RenderBox tile, double share) measure,
  ) {
    final children = getChildrenAsList();
    var start = 0;
    var height = 0.0;
    for (final count in _lines(width)) {
      final share = (width - _gap * (count - 1)) / count;
      height +=
          _levelHeight(
            children.sublist(start, start += count),
            share,
            (tile) => measure(tile, share),
          ) +
          _gap;
    }
    return math.max(0, height - _gap);
  }

  /// What a tile pads at its two sides, and over and under.
  double get _inset =>
      (_inner ? CatchSpacing.micro10 : CatchSurfacePadding.md.extent) * 2;

  /// The height of one [line] with its labels given the same room, without
  /// laying it out: a tile is as tall as [measure] says or as its stat needs.
  double _levelHeight(
    List<RenderBox> line,
    double share,
    double Function(RenderBox tile) measure,
  ) {
    final width = math.max(0, share - _inset).toDouble();
    final stats = [
      for (final tile in line) ?RenderCatchMetricLayout.within(tile),
    ];
    final room = stats
        .map((stat) => stat.dryLabelHeight(width))
        .fold<double>(0, math.max);
    return stats
        .map((stat) => stat.dryHeight(width, labelRoom: room) + _inset)
        .followedBy(line.map(measure))
        .reduce(math.max);
  }

  /// Gives the labels of a laid out [line] the room of the tallest.
  void _level(List<RenderBox> line) {
    final stats = [
      for (final tile in line) ?RenderCatchMetricLayout.within(tile),
    ];
    final room = stats.length < 2
        ? 0.0
        : stats.map((stat) => stat.labelHeight).reduce(math.max);
    if (stats.every((stat) => stat.labelRoom == room)) return;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final stat in stats) {
        stat.labelRoom = room;
      }
    });
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightAt(width, (tile, share) => tile.getMinIntrinsicHeight(share));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightAt(width, (tile, share) => tile.getMaxIntrinsicHeight(share));

  /// One tile to a line.
  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .map((tile) => tile.getMinIntrinsicWidth(double.infinity))
      .fold(0, math.max);

  /// Every tile on one line, each as wide as the widest.
  @override
  double computeMaxIntrinsicWidth(double height) => childCount == 0
      ? 0
      : getChildrenAsList()
                    .map((tile) => tile.getMaxIntrinsicWidth(double.infinity))
                    .fold<double>(0, math.max) *
                childCount +
            _gap * (childCount - 1);

  Size _layOut(BoxConstraints constraints, {required bool dry}) {
    assert(constraints.hasBoundedWidth, 'Number tiles share a known width.');
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    var start = 0;
    var top = 0.0;
    for (final count in _lines(width)) {
      final line = children.sublist(start, start += count);
      final share = (width - _gap * (count - 1)) / count;
      final loose = BoxConstraints.tightFor(width: share);
      if (!dry) {
        for (final tile in line) {
          tile.layout(loose, parentUsesSize: true);
        }
        _level(line);
      }
      final height = dry
          ? _levelHeight(line, share, (tile) => tile.getDryLayout(loose).height)
          : line
                .map(
                  (tile) =>
                      (tile..layout(loose, parentUsesSize: true)).size.height,
                )
                .reduce(math.max);
      if (!dry) {
        for (final (index, tile) in line.indexed) {
          // A hair short of tight: a tile given an exact size would keep a later
          // change of its own height to itself, and its line would not follow.
          tile.layout(
            BoxConstraints.tightFor(width: share).copyWith(
              minHeight: height,
              maxHeight: height + precisionErrorTolerance,
            ),
            parentUsesSize: true,
          );
          final along = index * (share + _gap);
          (tile.parentData! as _MetricParentData).offset = Offset(
            _textDirection == TextDirection.ltr ? along : width - share - along,
            top,
          );
        }
      }
      top += height + _gap;
    }
    return constraints.constrain(Size(width, math.max(0, top - _gap)));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layOut(constraints, dry: true);

  @override
  void performLayout() => size = _layOut(constraints, dry: false);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
