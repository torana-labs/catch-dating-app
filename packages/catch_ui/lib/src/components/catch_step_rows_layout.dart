import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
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
  });

  /// Several phone screens of rows, so most lists are built whole.
  static const step = 100;

  /// The room between the cards of [CatchSectionPlacement.spaced].
  static const double cardGap = CatchSpacing.s3;

  final List<Widget> children;

  /// Where the lines go: between the rows, also under the last, or nowhere,
  /// with or without a gap.
  final CatchSectionPlacement dividers;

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
    CatchFieldDividerGeometry(:final suppressesFieldDividers) =>
      suppressesFieldDividers,
    _ => false,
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
    return Column(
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
    );
  }
}
