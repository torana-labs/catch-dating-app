// catch_ui: internal
import 'package:catch_ui/src/primitives/catch_row_lines.dart';
import 'package:flutter/widgets.dart';

/// Joins a list's lit rows with the lines around them.
///
/// A row that is pressed, hovered or selected paints a band
/// (`CatchRowBandMarker`); the line above it and the line below it become part
/// of that band instead of showing beside it, as in the phone's own lists. The
/// list places this around its rows, its lines listen to it, and rows need to
/// know nothing about their neighbours.
class CatchRowLinesLayout extends SingleChildRenderObjectWidget {
  const CatchRowLinesLayout({super.key, required Widget super.child});

  @override
  RenderCatchRowLines createRenderObject(BuildContext context) =>
      RenderCatchRowLines();
}
