import 'package:flutter/widgets.dart';

/// What a top bar's controls sit on: its ground, a capsule of its own, or a
/// photo it floats over.
enum CatchTopBarTone {
  /// The bar's ground: controls are bare glyphs.
  solid,

  /// A see-through capsule that holds one or more controls: bare glyphs with a
  /// round press.
  glass,

  /// A hero image: controls sit on translucent circles so they read on it.
  media,
}

/// Publishes the tone of the `CatchTopBar` around its controls without
/// drawing anything. Toolbar actions and default bordered icon actions read
/// it to draw as the bar's controls do: a bare glyph on a solid bar, a
/// translucent circle over media, and their bordered square anywhere else.
class CatchTopBarScope extends InheritedWidget {
  const CatchTopBarScope({super.key, required this.tone, required super.child});

  final CatchTopBarTone tone;

  /// The enclosing bar's tone, or null outside a top bar.
  static CatchTopBarTone? toneOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchTopBarScope>()?.tone;

  @override
  bool updateShouldNotify(CatchTopBarScope oldWidget) => tone != oldWidget.tone;
}
