// catch_ui: internal
import 'package:flutter/widgets.dart';

/// Marks what sits right under a page's view switcher, which leaves more
/// clear space below itself than a bar does under its title. `CatchPageBody`
/// reads it, so a page's content starts the same distance below either one.
class CatchPageTabsScope extends InheritedWidget {
  const CatchPageTabsScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatchPageTabsScope>() != null;

  @override
  bool updateShouldNotify(CatchPageTabsScope oldWidget) => false;
}
