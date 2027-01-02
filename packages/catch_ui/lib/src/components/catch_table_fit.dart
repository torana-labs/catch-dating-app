// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_table.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The columns of a [CatchTable] at a width, and how large their labels are.
///
/// Enlarged labels can outgrow their columns. Then the widest column gives the
/// others room, down to half the table, and past that every label shrinks
/// alike, never below its usual size.
@immutable
class CatchTableFit {
  const CatchTableFit({required this.columns, required this.labelScale});

  factory CatchTableFit.of(
    BuildContext context,
    List<CatchTableColumn> columns,
    double maxWidth,
  ) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final same = CatchTableFit(columns: columns, labelScale: scale);
    if (columns.length < 2 || !maxWidth.isFinite) return same;
    final width = maxWidth - CatchSpacing.s2 * (columns.length - 1);
    final shares = columns.fold(0, (sum, column) => sum + column.flex);
    final widths = [for (final c in columns) width * c.flex / shares];
    final labels = [
      for (final column in columns)
        CatchText.lineWidth(
          context,
          column.label,
          CatchTextVariant.labelKicker,
        ),
    ];
    if (columns.indexed.every((c) => labels[c.$1] <= widths[c.$1])) return same;
    final widest = widths.indexOf(widths.reduce(math.max));
    double others(List<double> sizes) =>
        sizes.reduce((a, b) => a + b) - sizes[widest];
    final shrink = math.min<double>(1, width / 2 / others(labels));
    // What is left over widens them alike, to the share they had.
    final spread = math.max<double>(
      1,
      others(widths) / (others(labels) * shrink),
    );
    final wanted = [for (final label in labels) label * shrink * spread];
    return CatchTableFit(
      labelScale: math.max(1, scale * shrink),
      columns: [
        for (final (index, column) in columns.indexed)
          CatchTableColumn(
            label: column.label,
            variant: column.variant,
            flex: math.max(
              1,
              (index == widest ? width - others(wanted) : wanted[index])
                  .round(),
            ),
          ),
      ],
    );
  }

  final List<CatchTableColumn> columns;
  final double labelScale;
}
