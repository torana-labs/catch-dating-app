import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

/// When a rail wraps into rows instead of scrolling.
enum CatchRailMode { auto, never, always }

/// A horizontal row that scrolls with a peek of the next item, shared with
/// `@catch/web-ui`'s CatchRail. In [CatchRailMode.auto] it wraps into rows
/// once there is room for a desktop grid (840 and wider).
///
/// On a page its first item starts at the page's margin and the row runs to the
/// screen's edges, so what comes next passes under the edge and is not cut
/// short of it. In a section's box it runs to the box's sides.
class CatchRail extends StatelessWidget {
  const CatchRail({
    super.key,
    required this.label,
    required this.children,
    this.itemWidth,
    this.wrap = CatchRailMode.auto,
  });

  /// The list's accessible name.
  final String label;
  final List<Widget> children;

  /// Each item's width; null fits each item (a row of chips). Wrapped items
  /// are at least this wide and fill their row.
  final double? itemWidth;
  final CatchRailMode wrap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final spacing = itemWidth == null ? CatchSpacing.s2 : CatchSpacing.s3;
      final wraps = switch (wrap) {
        CatchRailMode.always => true,
        CatchRailMode.never => false,
        CatchRailMode.auto =>
          constraints.maxWidth >=
              GeneratedCatchWindowSizeTokens.expandedMinWidth,
      };
      var width = itemWidth;
      if (wraps && width != null) {
        // As the web's grid: as many as fit, sharing what is left, so the
        // rows end where everything else on the page does.
        final columns = math.max(
          1,
          (constraints.maxWidth + spacing) ~/ (width + spacing),
        );
        width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      }
      final items = [
        for (final child in children)
          width == null ? child : SizedBox(width: width, child: child),
      ];
      // As far as a pressed row's band reaches; none where that isn't known.
      final edges = catchIndexRowBand(
        context,
        constraints.maxWidth,
        tileBleed: 0,
      ).outsets;
      return Semantics(
        container: true,
        label: label,
        child: wraps
            ? Wrap(
                spacing: spacing,
                // A card's words stand under it, so the next row keeps clear
                // of them.
                runSpacing: itemWidth == null ? spacing : CatchSpacing.s6,
                children: items,
              )
            : OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                minWidth: constraints.maxWidth + edges.horizontal,
                maxWidth: constraints.maxWidth + edges.horizontal,
                alignment: Alignment(
                  edges.horizontal == 0
                      ? 0
                      : 2 * edges.left / edges.horizontal - 1,
                  0,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: edges,
                  child: RepaintBoundary(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: spacing,
                      children: items,
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
