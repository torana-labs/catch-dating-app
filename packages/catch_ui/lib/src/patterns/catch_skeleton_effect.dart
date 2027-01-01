// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// One paint and motion policy for every Catch loading composition.
///
/// A lone shape is the grey of a box. [inBoxes], the shapes stand in the boxes
/// of the real content, so they are a line's ink on that grey.
PaintingEffect catchSkeletonEffect(
  BuildContext context, {
  bool inBoxes = false,
}) {
  final t = CatchTokens.of(context);
  // Solid, so the light crossing it never darkens it.
  final base = inBoxes ? Color.alphaBlend(t.line, t.tile) : t.tile;
  final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations == true;
  return reduceMotion
      ? SolidColorEffect(color: base)
      : ShimmerEffect(
          baseColor: base,
          highlightColor: inBoxes ? t.tile : t.ground,
          duration: CatchMotion.skeletonShimmer,
        );
}
