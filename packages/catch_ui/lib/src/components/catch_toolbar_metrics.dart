import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';

/// One geometry contract for navigation, selectors and collapsed search.
abstract final class CatchToolbarMetrics {
  static const double visualExtent = CatchLayout.iconButtonNavSize;
  static const double gap = CatchComponentLayout.toolbarGap;
  static double get targetExtent =>
      math.max(visualExtent, CatchPlatformTokens.minimumInteractiveExtent);
}
