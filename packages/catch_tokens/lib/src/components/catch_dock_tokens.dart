import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';

/// Exact component tokens for CatchDock's bar and the fade a screen draws
/// above it (bottom bar review, 23 Dec 2026).
abstract final class CatchDockTokens {
  /// The clear-to-solid zone over the page, above the bar: the page's own
  /// ground, clear at the top. Taps pass through it.
  static const double fadeExtent = CatchSpacing.s10;

  /// Solid ground between the fade and the bar's first content.
  static const double solidLead = CatchSpacing.s2;

  /// The narrowest primary action beside a secondary one.
  static const double primaryMinWidth = 150;

  /// The primary's largest share of the row beside a secondary action. A
  /// label that needs more takes its own full-width line.
  static const double primaryMaxWidthRatio = 0.6;

  /// What a primary's leading icon adds to its label's width.
  static const double primaryIconReserve =
      CatchIconSize.md + CatchSpacing.micro6;

  /// Between the secondary's label and the primary, at least.
  static const double actionGap = CatchSpacing.s4;

  /// Between the secondary and the primary once they stack.
  static const double stackedGap = CatchSpacing.s1;
}
