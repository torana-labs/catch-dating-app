// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Whether a list row sits in a box that clips it, so what it paints while it
/// is pressed runs to the sides of that box instead of the page's.
class CatchRowClipScope extends InheritedWidget {
  const CatchRowClipScope({
    super.key,
    required this.clips,
    required super.child,
  });

  final bool clips;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchRowClipScope>()?.clips ??
      false;

  @override
  bool updateShouldNotify(CatchRowClipScope oldWidget) =>
      clips != oldWidget.clips;
}
