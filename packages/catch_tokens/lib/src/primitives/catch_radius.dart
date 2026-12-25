import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';

/// Corner radius constants from the design-system radius scale.
abstract final class CatchRadius {
  static const double none = GeneratedCatchRadiusTokens.none;
  static const double xs = GeneratedCatchRadiusTokens.xs;
  static const double sm = GeneratedCatchRadiusTokens.sm;
  static const double md = GeneratedCatchRadiusTokens.md;
  static const double lg = GeneratedCatchRadiusTokens.lg;
  static const double xl = GeneratedCatchRadiusTokens.xl;

  /// Alias of [sm]; P7 deletes it.
  static const double interactiveTile =
      GeneratedCatchRadiusTokens.interactiveTile;
  static const double pill = GeneratedCatchRadiusTokens.pill;

  /// Every button, icon buttons included: a 10px rectangle ([sm]; owner
  /// decision 14 Dec 2026, amending blueprint D26).
  static const double button = GeneratedCatchRadiusTokens.button;
}
