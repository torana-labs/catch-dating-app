// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Marks what a page draws over itself, in its `overlay` slot, rather than on
/// a route of its own. Nothing dims the page for a sheet there, or holds it to
/// the bottom edge, so the sheet does both.
///
/// `CatchScreen` and `CatchAppShell` set it, so no page has to say it.
class CatchOverlayScope extends InheritedWidget {
  const CatchOverlayScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchOverlayScope>() != null;

  @override
  bool updateShouldNotify(CatchOverlayScope oldWidget) => false;
}
