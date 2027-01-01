import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_field_lanes.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_notice.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_section_surface_layout.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:material_ui/material_ui.dart';

/// The rows and the lines between them, each line starting where the text of
/// the rows it separates starts, built a screen at a time inside a scrolling
/// page: first what shows, then on until two more screens wait below. Outside
/// a page there is no scroll to wait for, so every row is built.
///
/// `CatchSection` and `CatchTable` place it; product code calls those.
class CatchStepRowsLayout extends StatefulWidget {
  const CatchStepRowsLayout({
    super.key,
    required this.children,
    this.dividers = CatchSectionPlacement.none,
    this.pieces = false,
  });

  /// The room between the cards of [CatchSectionPlacement.spaced].
  static const double cardGap = CatchSpacing.s3;

  final List<Widget> children;

  /// Where the lines go: between the rows, also under the last, or nowhere,
  /// with or without a gap.
  final CatchSectionPlacement dividers;

  /// Android's list: each row is its own box, [pieceGap] apart, with full
  /// corners only at the two ends of the list. Paragraphs that follow each
  /// other are one piece of writing, so they share a box.
  final bool pieces;

  /// The gap and the inner corners of [pieces].
  static const double pieceGap = CatchSpacing.micro2;
  static const double pieceCorner = CatchSpacing.s1;

  /// Whether [row] is a field with its own outline or a paragraph.
  static bool drawsEdge(Widget row) =>
      _CatchStepRowsLayoutState._drawsEdge(row);

  /// Whether [row] is a field with its own outline, alone or in lanes.
  static bool isOutlinedField(Widget row) => switch (row) {
    CatchFieldDividerGeometry(:final suppressesFieldDividers) =>
      suppressesFieldDividers,
    CatchFieldLanes(pairedValues: != null) => true,
    CatchFieldLanes(:final child?) => isOutlinedField(child),
    _ => false,
  };

  @override
  State<CatchStepRowsLayout> createState() => _CatchStepRowsLayoutState();
}

class _CatchStepRowsLayoutState extends State<CatchStepRowsLayout> {
  /// What a phone held sideways shows, and enough to grow from when the
  /// screen's height is not known.
  static const _fewest = 8;

  ScrollPosition? _scroll;

  /// The most rows that fit on the screen, each as short as a finger allows.
  int _screenful = _fewest;

  /// How many rows are built. A row once built stays, so it keeps its state.
  int _built = _fewest;
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rows =
        MediaQuery.sizeOf(context).height /
        CatchPlatformTokens.minimumInteractiveExtent;
    _screenful = math.max(_fewest, rows.ceil());
    _built = math.max(_built, _screenful);
    final scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (scroll == _scroll) return;
    _scroll?.removeListener(_checkSoon);
    _scroll = scroll?..addListener(_checkSoon);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_checkSoon);
    super.dispose();
  }

  bool get _hasMore => _scroll != null && _built < widget.children.length;

  /// After the frame, because the page can move while it is being laid out.
  void _checkSoon() {
    if (!_hasMore || _checking) return;
    _checking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (mounted) _buildAhead();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Adds a screen while the last built row is within two screens of view.
  void _buildAhead() {
    final box = context.findRenderObject();
    final page = _scroll?.context.storageContext.findRenderObject();
    if (!_hasMore || box is! RenderBox || page is! RenderBox) return;
    if (!box.hasSize || !page.hasSize) return;
    final end = box.localToGlobal(Offset(0, box.size.height), ancestor: page);
    if (end.dy > page.size.height * 3) return;
    setState(() => _built += _screenful);
  }

  /// A field with its own outline needs no line beside it, and neither does a
  /// paragraph: it introduces or explains the rows, it isn't one of them.
  static bool _drawsEdge(Widget row) => switch (row) {
    CatchText() => true,
    _ => CatchStepRowsLayout.isOutlinedField(row),
  };

  @override
  Widget build(BuildContext context) {
    final rows = widget.children;
    final line = switch (widget.dividers) {
      CatchSectionPlacement.between || CatchSectionPlacement.all =>
        const CatchRowDividerLayout(child: CatchDivider.section()),
      CatchSectionPlacement.none || CatchSectionPlacement.spaced => null,
    };
    final count = _hasMore ? _built : rows.length;
    // The last row built can still be near: the first screen has two to follow.
    _checkSoon();
    if (widget.pieces) {
      final pieces = <List<Widget>>[];
      for (final row in rows.take(count)) {
        final before = pieces.lastOrNull?.last;
        // A notice says why the row under it failed, so they share a box.
        if (before is CatchSectionNotice ||
            row is CatchText && before is CatchText) {
          pieces.last.add(row);
        } else {
          pieces.add([row]);
        }
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: CatchStepRowsLayout.pieceGap,
        children: [
          for (final (index, piece) in pieces.indexed)
            CatchSectionSurface(
              corners: BorderRadius.vertical(
                top: Radius.circular(
                  index == 0 ? CatchRadius.md : CatchStepRowsLayout.pieceCorner,
                ),
                bottom: Radius.circular(
                  index == pieces.length - 1 && count == rows.length
                      ? CatchRadius.md
                      : CatchStepRowsLayout.pieceCorner,
                ),
              ),
              child: piece.length == 1
                  ? piece.single
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, row) in piece.indexed)
                          if (index > 0 &&
                              piece[index - 1] is CatchSectionNotice)
                            CatchSectionSurfaceLayout(below: false, child: row)
                          else
                            row,
                      ],
                    ),
            ),
        ],
      );
    }
    bool lineOver(int index) =>
        line != null &&
        index > 0 &&
        index < count &&
        // A notice belongs to the row under it.
        rows[index - 1] is! CatchSectionNotice &&
        !_drawsEdge(rows[index - 1]) &&
        !_drawsEdge(rows[index]);
    final lineUnderLast =
        widget.dividers == CatchSectionPlacement.all && count == rows.length;
    return CatchRowLinesLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: widget.dividers == CatchSectionPlacement.spaced
            ? CatchStepRowsLayout.cardGap
            : 0,
        children: [
          for (var index = 0; index < count; index++) ...[
            if (lineOver(index)) ?line,
            if (line == null)
              rows[index]
            else
              // A row brings its own room; a bar or a map would touch the line.
              CatchSectionSurfaceLayout(
                key: rows[index].key == null
                    ? null
                    : ValueKey<Key>(rows[index].key!),
                above:
                    lineOver(index) ||
                    index > 0 && rows[index - 1] is CatchSectionNotice,
                below:
                    lineOver(index + 1) ||
                    lineUnderLast && index == rows.length - 1,
                // Its padding is inside its tint, so it is no room to a line.
                child: index > 0 && rows[index] is CatchSectionNotice
                    ? Padding(
                        padding: const EdgeInsets.only(top: CatchSpacing.s3),
                        child: rows[index],
                      )
                    : rows[index],
              ),
          ],
          if (lineUnderLast) ?line,
        ],
      ),
    );
  }
}
