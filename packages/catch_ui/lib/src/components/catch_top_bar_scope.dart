import 'package:flutter/widgets.dart';

/// Marks what a `CatchTopBar` holds, without drawing anything. Toolbar actions
/// and default bordered icon actions read it to draw as the bar's controls do:
/// a bare glyph, since the bar's own capsule is the shape around it, and their
/// bordered square anywhere else.
class CatchTopBarScope extends InheritedWidget {
  const CatchTopBarScope({super.key, required super.child});

  /// Whether [context] is inside a top bar.
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchTopBarScope>() != null;

  @override
  bool updateShouldNotify(CatchTopBarScope oldWidget) => false;
}
