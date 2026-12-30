// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// One paint and motion policy for every Catch loading composition.
///
/// A [box] is drawn like the gray boxes of the page. Words, pictures and
/// controls are a step darker, so they show inside a box as well as beside it.
PaintingEffect catchSkeletonEffect(BuildContext context, {bool box = false}) {
  final t = CatchTokens.of(context);
  final color = box ? t.tile : t.line;
  final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations == true;
  return reduceMotion
      ? SolidColorEffect(color: color)
      : ShimmerEffect(
          baseColor: color,
          highlightColor: box ? t.ground : color.withValues(alpha: color.a / 3),
          duration: CatchMotion.skeletonShimmer,
        );
}
