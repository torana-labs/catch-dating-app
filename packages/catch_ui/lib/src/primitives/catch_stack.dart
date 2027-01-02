import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_line_width.dart';
import 'package:catch_ui/src/primitives/catch_sections_layout.dart';
import 'package:flutter/widgets.dart';

enum CatchStackDirection { column, row }

/// Cross-axis placement. A column with none set gives every child its full
/// width when it has one, as the web's flex box stretches its blocks (a
/// child's own width does not survive it, so a column that keeps widths sets
/// [start]; and under an intrinsic-sizing parent, which cannot measure it, set
/// one); a row with none set top-aligns its children.
enum CatchStackAlign { start, center, end, stretch, baseline }

/// Main-axis placement. A row fills its width, so it can spread its children;
/// a column is as tall as its children.
enum CatchStackJustify { start, center, end, between }

/// A spacing token between children. [section] is the gap between a page's
/// sections: 28 on a phone and in a narrow pane, and 40 wider.
/// `@catch/web-ui` takes the same steps as numbers.
enum CatchStackGap {
  none(CatchSpacing.s0),
  g2(CatchSpacing.micro2),
  g4(CatchSpacing.s1),
  g6(CatchSpacing.micro6),
  g8(CatchSpacing.s2),
  g12(CatchSpacing.s3),
  g16(CatchSpacing.s4),
  g20(CatchSpacing.s5),
  g24(CatchSpacing.s6),
  g28(CatchSpacing.s7),
  g32(CatchSpacing.s8),
  g40(CatchSpacing.s10),
  g48(CatchSpacing.s12),
  g64(CatchSpacing.s16),
  section(null);

  const CatchStackGap(this._extent);

  final double? _extent;

  /// The gap in pixels at [sizeClass].
  double resolve(CatchWindowSize sizeClass) =>
      _extent ??
      (sizeClass == CatchWindowSize.compact
          ? GeneratedCatchLayoutTokens.sectionGapCompact
          : GeneratedCatchLayoutTokens.sectionGapWide);
}

/// Which child of a [CatchStack.rail] keeps its own width.
enum CatchStackPlacement { start, end }

/// Lays children out in a column or a row with a token gap.
///
/// [equal] (rows only) gives the children equal shares of the width; on a
/// phone at large text it becomes a column, so no share cuts a word in half.
/// One line of a grid is a [CatchStack.gridLine], which stays a row.
/// Buttons in an equal row, or in a [CatchStack.rail], give up some of the space
/// beside their labels, and stack whenever a label would still not fit on one
/// line ([CatchLineWidth]). [wrap] flows the children onto new runs with the
/// gap between runs too. A column with the [CatchStackGap.section] gap is spaced
/// like the page around it: by its pane, and with no gap for a section that
/// draws nothing. Beside words without a box ([CatchLineWidth.bare]) a row's
/// children stand at least 16 apart.
///
/// Framework `Column` and `Row` stay legal for arrangement; this is what a body
/// uses when it wants a token gap.
class CatchStack extends StatelessWidget {
  const CatchStack({
    super.key,
    this.direction = CatchStackDirection.column,
    this.gap = CatchStackGap.g12,
    this.align,
    this.justify,
    this.wrap = false,
    this.equal = false,
    required this.children,
  }) : _rail = null,
       _isGridLine = false;

  /// Two children on one line: the one on [side] keeps its own width and the
  /// other takes the rest. They centre on the line, and stack on a phone at
  /// large text. Two buttons are both `fullWidth`: they fill the column when
  /// they stack.
  const CatchStack.rail({
    super.key,
    CatchStackPlacement side = CatchStackPlacement.end,
    this.gap = CatchStackGap.g12,
    required this.children,
  }) : direction = CatchStackDirection.row,
       align = null,
       justify = null,
       wrap = false,
       equal = false,
       _rail = side,
       _isGridLine = false;

  /// One line of a grid, such as photos or the hours of a timetable: its
  /// children share the width, and it stays a row at large text, where any
  /// other equal row on a phone becomes a column.
  const CatchStack.gridLine({
    super.key,
    this.gap = CatchStackGap.g12,
    this.align,
    required this.children,
  }) : direction = CatchStackDirection.row,
       justify = null,
       wrap = false,
       equal = true,
       _rail = null,
       _isGridLine = true;

  /// From this text size on a phone, an equal share cuts words such as
  /// "Waitlist" and "Directions" in half.
  static const double _largeText = 1.6;

  final CatchStackDirection direction;
  final CatchStackGap gap;
  final CatchStackAlign? align;
  final CatchStackJustify? justify;
  final bool wrap;
  final bool equal;
  final bool _isGridLine;
  final CatchStackPlacement? _rail;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final sizeClass = CatchRootScope.sizeClassOf(context);
    final isRow = direction == CatchStackDirection.row;
    final isEqual = equal && isRow;
    var crossAlign = align;
    if (gap == CatchStackGap.section &&
        !isRow &&
        !wrap &&
        justify == null &&
        (crossAlign == null || crossAlign == CatchStackAlign.stretch)) {
      return CatchSectionsLayout(children: children);
    }
    final spacing = gap.resolve(CatchRootScope.paneClassOf(context));
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final largeText =
        sizeClass == CatchWindowSize.compact && textScale >= _largeText;
    if (isEqual && !_isGridLine && largeText) {
      return CatchStack(
        gap: gap,
        align: CatchStackAlign.stretch,
        children: children,
      );
    }
    // The children that measure their label; null for anything else.
    late final buttons = [
      for (final child in children)
        if (child case final CatchLineWidth button) button else null,
    ];
    // Words are as tall as a finger needs and a page's button is taller, so
    // buttons beside each other share one middle line.
    if (isRow && !isEqual && !buttons.contains(null)) {
      crossAlign ??= CatchStackAlign.center;
    }
    final minShare = isEqual && !_isGridLine
        ? buttons.nonNulls
              .map((button) => button.leastLineWidthOf(context))
              .fold(0.0, math.max)
        : 0.0;
    if (minShare > 0) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final fitting =
              (constraints.maxWidth + spacing) ~/ (minShare + spacing);
          // The most to a line that leaves every line full.
          final perLine = [
            for (var count = children.length; count > 1; count -= 1)
              if (count <= fitting && children.length % count == 0) count,
          ].firstOrNull;
          if (perLine == null) {
            final collapsed =
                align == CatchStackAlign.center || align == CatchStackAlign.end;
            return CatchStack(
              gap: gap,
              align: collapsed ? align : null,
              children: children,
            );
          }
          final lines = [
            for (var start = 0; start < children.length; start += perLine)
              CatchStack.gridLine(
                gap: gap,
                align: align,
                children: children.sublist(start, start + perLine),
              ),
          ];
          return lines.length == 1
              ? lines.single
              : CatchStack(
                  gap: gap,
                  align: CatchStackAlign.stretch,
                  children: lines,
                );
        },
      );
    }
    final axis = isRow ? Axis.horizontal : Axis.vertical;

    if (_rail case final rail?) {
      assert(children.length == 2, 'A rail row has two children.');
      final railFirst = rail == CatchStackPlacement.start;
      final railChild = railFirst ? children.first : children.last;
      final mainChild = Expanded(
        child: railFirst ? children.last : children.first,
      );
      final stacked = CatchStack(
        gap: gap,
        align: CatchStackAlign.stretch,
        children: children,
      );
      if (largeText) return stacked;
      final railButton = railFirst ? buttons.first : buttons.last;
      final mainButton = railFirst ? buttons.last : buttons.first;
      if (railButton == null || mainButton == null) {
        final sizedRail = railButton == null
            ? railChild
            : SizedBox(
                width: railButton.lineWidthOf(context),
                child: railChild,
              );
        return Row(
          spacing: spacing,
          children: railFirst ? [sizedRail, mainChild] : [mainChild, sizedRail],
        );
      }
      assert(
        railButton.fullWidth && mainButton.fullWidth,
        'Both buttons of a rail are fullWidth: they fill the column when they '
        'stack.',
      );
      // The rail keeps its usual width while the other button has its least.
      final usual = railButton.lineWidthOf(context);
      final least = railButton.leastLineWidthOf(context);
      final mainLeast = mainButton.leastLineWidthOf(context);
      return LayoutBuilder(
        builder: (_, constraints) {
          final left = constraints.maxWidth - spacing - mainLeast;
          if (left < least) return stacked;
          final sizedRail = SizedBox(
            width: math.min(usual, left),
            child: railChild,
          );
          return Row(
            spacing: spacing,
            children: railFirst
                ? [sizedRail, mainChild]
                : [mainChild, sizedRail],
          );
        },
      );
    }

    // Words without a box read as part of what stands 8 px beside them. What
    // is before the gap makes it 16, so words on a new line start where it
    // does; in a plain row a child that stretches can't, so the words do.
    final apart = math.max(0.0, CatchSpacing.s4 - spacing);
    bool bareAt(int index) =>
        index >= 0 &&
        index < children.length &&
        (buttons[index]?.bare ?? false);
    bool widens(int index) => wrap || buttons[index] != null;
    double roomBefore(int index) =>
        index > 0 && bareAt(index) && !widens(index - 1) ? apart : 0;
    double roomAfter(int index) =>
        index + 1 < children.length &&
            widens(index) &&
            (bareAt(index) || bareAt(index + 1))
        ? apart
        : 0;
    final spaced = !isRow || isEqual || apart == 0
        ? children
        : [
            for (final (index, child) in children.indexed)
              if (roomBefore(index) + roomAfter(index) == 0)
                child
              else
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: roomBefore(index),
                    end: roomAfter(index),
                  ),
                  child: child,
                ),
          ];

    if (wrap) {
      return Wrap(
        direction: axis,
        spacing: spacing,
        runSpacing: spacing,
        alignment: switch (justify) {
          null || CatchStackJustify.start => WrapAlignment.start,
          CatchStackJustify.center => WrapAlignment.center,
          CatchStackJustify.end => WrapAlignment.end,
          CatchStackJustify.between => WrapAlignment.spaceBetween,
        },
        crossAxisAlignment: switch (crossAlign) {
          CatchStackAlign.center => WrapCrossAlignment.center,
          CatchStackAlign.end => WrapCrossAlignment.end,
          _ => WrapCrossAlignment.start,
        },
        children: spaced,
      );
    }

    final mainAlign = switch (justify) {
      null || CatchStackJustify.start => MainAxisAlignment.start,
      CatchStackJustify.center => MainAxisAlignment.center,
      CatchStackJustify.end => MainAxisAlignment.end,
      CatchStackJustify.between => MainAxisAlignment.spaceBetween,
    };
    final items = [
      for (final child in spaced) isEqual ? Expanded(child: child) : child,
    ];

    if (!isRow && crossAlign == null) {
      // An unset column stretches its children when it has a width to give,
      // and starts them when it does not (inside a row or a horizontal list).
      return LayoutBuilder(
        builder: (context, constraints) => Flex(
          direction: axis,
          spacing: spacing,
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: mainAlign,
          crossAxisAlignment: constraints.hasBoundedWidth
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.start,
          children: items,
        ),
      );
    }
    final baseline = crossAlign == CatchStackAlign.baseline && isRow;
    return Flex(
      direction: axis,
      spacing: spacing,
      mainAxisSize: isRow ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: mainAlign,
      crossAxisAlignment: switch (crossAlign) {
        null || CatchStackAlign.start => CrossAxisAlignment.start,
        CatchStackAlign.center => CrossAxisAlignment.center,
        CatchStackAlign.end => CrossAxisAlignment.end,
        CatchStackAlign.stretch => CrossAxisAlignment.stretch,
        // A column has no baseline to share; its children start-align.
        CatchStackAlign.baseline =>
          baseline ? CrossAxisAlignment.baseline : CrossAxisAlignment.start,
      },
      textBaseline: baseline ? TextBaseline.alphabetic : null,
      children: items,
    );
  }
}
