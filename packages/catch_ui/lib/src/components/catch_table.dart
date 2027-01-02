import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_step_rows_layout.dart';
import 'package:catch_ui/src/components/catch_table_cell.dart';
import 'package:catch_ui/src/components/catch_table_fit.dart';
import 'package:catch_ui/src/primitives/catch_divider.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Where a [CatchTable] column places its label and cells.
enum CatchTablePlacement { start, end }

/// What a [CatchTable] column holds, as the system Table column kind: [text],
/// a two-line [title], right-aligned [number] figures or a [badge]. A
/// [number] column places its label and cells at the end.
enum CatchTableColumnVariant { text, title, number, badge }

/// One column of a [CatchTable]: header label, what it holds and its share of
/// the width.
@immutable
class CatchTableColumn {
  const CatchTableColumn({
    required this.label,
    this.flex = 1,
    this.variant = CatchTableColumnVariant.text,
  });

  final String label;

  /// The share of the table's width.
  final int flex;
  final CatchTableColumnVariant variant;

  /// Figures stand at the end, everything else at the start.
  CatchTablePlacement get placement => variant == CatchTableColumnVariant.number
      ? CatchTablePlacement.end
      : CatchTablePlacement.start;
}

/// Data table: a sentence-case header in the small grey label voice over
/// hairline-divided rows, with no frame of its own; cells run flush to the
/// table's edges, as the system Table draws it on the web.
///
/// Columns are published through [CatchTableScope], so each [CatchTableRow]
/// lays its cells out against the same widths. [label] names the table for
/// screen readers.
///
/// The system Table passes data: columns with a [CatchTableColumnVariant]
/// and rows built with [CatchTableRow.cells].
class CatchTable extends StatelessWidget {
  const CatchTable({
    super.key,
    required this.columns,
    this.children = const [],
    this.label,
  });

  final List<CatchTableColumn> columns;
  final List<Widget> children;

  /// The table caption read aloud: "Guests by household".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Only enlarged labels can outgrow their columns. Otherwise the table
    // measures nothing, so it still tells a parent its natural size.
    final table = scale <= 1
        ? CatchTableLayout(
            fit: CatchTableFit(columns: columns, labelScale: scale),
            children: children,
          )
        : LayoutBuilder(
            builder: (context, constraints) => CatchTableLayout(
              fit: CatchTableFit.of(context, columns, constraints.maxWidth),
              children: children,
            ),
          );
    final label = this.label;
    if (label == null) return table;
    return Semantics(container: true, label: label, child: table);
  }
}

/// The labels over the divided rows of a [CatchTable], in the columns of [fit].
class CatchTableLayout extends StatelessWidget {
  const CatchTableLayout({
    super.key,
    required this.fit,
    required this.children,
  });

  final CatchTableFit fit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return CatchTableScope(
      columns: fit.columns,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: CatchSpacing.micro10),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: fit.labelScale,
              child: Row(
                children: [
                  for (final (index, column) in fit.columns.indexed) ...[
                    if (index > 0) const SizedBox(width: CatchSpacing.s2),
                    Expanded(
                      flex: column.flex,
                      child: CatchText(
                        column.label,
                        variant: CatchTextVariant.labelKicker,
                        tone: CatchTextTone.secondary,
                        align: column.placement == CatchTablePlacement.end
                            ? TextAlign.right
                            : null,
                        maxLines: 1,
                        fitWords: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          CatchStepRowsLayout(children: children),
        ],
      ),
    );
  }
}

/// One divided row of a [CatchTable]; each cell takes its column's width and
/// placement.
class CatchTableRow extends StatelessWidget {
  /// The system Table row as data: one [CatchTableCell] per column. An
  /// [onTap] makes the whole row pressable (open it in the inspector).
  const CatchTableRow.cells({super.key, required this.cells, this.onTap});

  /// The data cells, in column order.
  final List<CatchTableCell> cells;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final columns = CatchTableScope.columnsOf(context);
    final children = [
      for (final (index, cell) in cells.indexed)
        if (cell.badge case final badge?)
          badge
        else if (cell.variant == CatchTableCellVariant.title)
          Column(
            crossAxisAlignment:
                index < columns.length &&
                    columns[index].placement == CatchTablePlacement.end
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              CatchText(
                cell.text,
                variant: CatchTextVariant.titleRow,
                maxLines: 3,
                fitWords: true,
              ),
              if (cell.subtitle case final subtitle?)
                CatchText(
                  subtitle,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                  maxLines: 1,
                ),
            ],
          )
        else
          Semantics(
            // A figure alone says nothing without its column.
            label:
                cell.variant == CatchTableCellVariant.number &&
                    index < columns.length
                ? columns[index].label
                : null,
            child: CatchText(
              cell.text,
              variant: CatchTextVariant.bodySmall,
              tone: switch (cell.tone) {
                null => CatchTextTone.primary,
                CatchTableCellTone.secondary => CatchTextTone.secondary,
              },
              numeric: cell.variant == CatchTableCellVariant.number,
              align:
                  index < columns.length &&
                      columns[index].placement == CatchTablePlacement.end
                  ? TextAlign.end
                  : null,
              maxLines: 2,
              fitWords: true,
            ),
          ),
    ];
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: CatchSpacing.micro10),
      child: Row(
        children: [
          for (final (index, cell) in children.indexed) ...[
            if (index > 0) const SizedBox(width: CatchSpacing.s2),
            Expanded(
              flex: index < columns.length ? columns[index].flex : 1,
              child: Align(
                alignment:
                    index < columns.length &&
                        columns[index].placement == CatchTablePlacement.end
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: cell,
              ),
            ),
          ],
        ],
      ),
    );
    final onTap = this.onTap;
    // Its own layer, as a list's row has.
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (onTap == null)
            row
          else
            CatchRowPressSurface(
              onTap: onTap,
              bandBuilder: CatchIndexRow.bandFor,
              child: row,
            ),
          // Apart from the row, so it joins the band of either row it touches.
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: CatchRowDividerLayout.asDrawn(
                child: CatchDivider.section(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Publishes a [CatchTable]'s columns to its rows.
class CatchTableScope extends InheritedWidget {
  const CatchTableScope({
    super.key,
    required this.columns,
    required super.child,
  });

  final List<CatchTableColumn> columns;

  /// The enclosing table's columns, or none outside a table.
  static List<CatchTableColumn> columnsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchTableScope>()?.columns ??
      const [];

  @override
  bool updateShouldNotify(CatchTableScope oldWidget) =>
      columns != oldWidget.columns;
}
