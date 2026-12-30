// catch_ui: internal
import 'package:catch_ui/src/primitives/catch_row_lines.dart';
import 'package:flutter/widgets.dart';

/// Marks [child], the paint of a row's band, for the lines beside it.
class CatchRowBandMarker extends SingleChildRenderObjectWidget {
  const CatchRowBandMarker({
    super.key,
    required this.lit,
    required this.fill,
    required Widget super.child,
  });

  final bool lit;

  /// The band's colour, or null when its corners are round.
  final Color? fill;

  @override
  RenderCatchRowBand createRenderObject(BuildContext context) =>
      RenderCatchRowBand(lit: lit, fill: fill);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchRowBand renderObject,
  ) => renderObject.update(lit: lit, fill: fill);
}
