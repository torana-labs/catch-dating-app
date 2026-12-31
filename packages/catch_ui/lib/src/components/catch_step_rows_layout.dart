import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_field_lanes.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:material_ui/material_ui.dart';

/// The rows and the lines between them, each line starting where the text of
/// the rows it separates starts, built a step at a time inside a
/// scrolling page. Outside one there is no scroll to wait for, so every row
/// is built.
///
/// `CatchSection` and `CatchTable` place it; product code calls those.
class CatchStepRowsLayout extends StatefulWidget {
  const CatchStepRowsLayout({
    super.key,
    required this.children,
    this.dividers = CatchSectionPlacement.none,
    this.pieces = false,
  });

  /// Several phone screens of rows, so most lists are built whole.
  static const step = 100;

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
  ScrollPosition? _scroll;
  int _built = CatchStepRowsLayout.step;
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  /// Adds a step while the last built row is within two screens of view.
  void _buildAhead() {
    final box = context.findRenderObject();
    final page = _scroll?.context.storageContext.findRenderObject();
    if (!_hasMore || box is! RenderBox || page is! RenderBox) return;
    if (!box.hasSize || !page.hasSize) return;
    final end = box.localToGlobal(Offset(0, box.size.height), ancestor: page);
    if (end.dy > page.size.height * 3) return;
    setState(() => _built += CatchStepRowsLayout.step);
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
    // A step can still end in view: a short row, a tall window.
    _checkSoon();
    if (widget.pieces) {
      final pieces = <List<Widget>>[];
      for (final row in rows.take(count)) {
        if (row is CatchText && pieces.lastOrNull?.last is CatchText) {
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
                      children: piece,
                    ),
            ),
        ],
      );
    }
    return CatchRowLinesLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: widget.dividers == CatchSectionPlacement.spaced
            ? CatchStepRowsLayout.cardGap
            : 0,
        children: [
          for (var index = 0; index < count; index++) ...[
            if (index > 0 &&
                !_drawsEdge(rows[index - 1]) &&
                !_drawsEdge(rows[index]))
              ?line,
            rows[index],
          ],
          if (widget.dividers == CatchSectionPlacement.all &&
              count == rows.length)
            ?line,
        ],
      ),
    );
  }
}
