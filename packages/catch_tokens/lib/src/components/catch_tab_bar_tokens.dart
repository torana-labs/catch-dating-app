import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';

/// Exact component tokens for CatchTabBar's avatar destination (top bar
/// review, 20 Dec 2026): the Organizer tab draws the organizer you act as.
abstract final class CatchTabBarTokens {
  /// The avatar's diameter, the same as a tab glyph's box.
  static const double avatarExtent = CatchSpacing.s6;

  /// The ring the avatar gains while its tab is current, drawn outside the
  /// photo so the logo keeps its size.
  static const double avatarRing = CatchStroke.avatarRing;
}
