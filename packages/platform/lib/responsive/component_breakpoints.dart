/// Component-level layout breakpoints, in logical pixels.
///
/// Compared against the component's **local** box width through
/// `CatchViewport.atWidth` — not the window size — so an individual
/// widget can reflow based on the space it is actually given.
///
/// Deliberately distinct from `CatchWindowSize` in `package:catch_tokens/catch_tokens.dart`, which
/// classifies the whole window into Material 3 size classes (compact / medium /
/// expanded). Use [CatchWindowSize] for app-shell decisions (bottom bar vs nav
/// rail); use these for in-widget reflow. Migrated verbatim from `CatchLayout`.
abstract final class ComponentBreakpoints {
  /// Spatial Host controls add drag-and-drop at a tablet-sized local width;
  /// tap selection remains the universal interaction.
  static const double eventSuccessSpatialDragBreakpoint = 720.0;

  /// The selected Room placement card keeps identity and its move action on
  /// one row whenever both retain a usable tap and copy width.
  static const double eventSuccessSelectedPlacementInlineBreakpoint = 300.0;
}
