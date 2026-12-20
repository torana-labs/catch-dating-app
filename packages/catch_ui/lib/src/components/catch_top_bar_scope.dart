import 'package:flutter/widgets.dart';

/// What a top bar sits on: its own ground, or a photo it floats over.
enum CatchTopBarSurface {
  /// The bar's ground: controls are bare glyphs.
  solid,

  /// A hero image: controls sit on translucent circles so they read on it.
  media,
}

/// Publishes the surface of the `CatchTopBar` around its controls without
/// drawing anything. Toolbar actions (`CatchIconAction.toolbar`) read it to
/// draw as the bar's controls do: a bare glyph on a solid bar, a translucent
/// circle over media, and their bordered square anywhere else.
class CatchTopBarScope extends InheritedWidget {
  const CatchTopBarScope({
    super.key,
    required this.surface,
    required super.child,
  });

  final CatchTopBarSurface surface;

  /// The enclosing bar's surface, or null outside a top bar.
  static CatchTopBarSurface? surfaceOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchTopBarScope>()?.surface;

  @override
  bool updateShouldNotify(CatchTopBarScope oldWidget) =>
      surface != oldWidget.surface;
}
