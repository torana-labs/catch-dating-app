import 'package:flutter/widgets.dart';

/// How much of a page's scroll its bars cover, top and bottom.
///
/// A shell that draws navigation over its body says so here, and the field
/// being typed in scrolls clear of it.
class CatchFieldVisibilityScope extends InheritedWidget {
  const CatchFieldVisibilityScope({
    super.key,
    required this.bottomObstruction,
    this.topObstruction = 0,
    required super.child,
  }) : assert(bottomObstruction >= 0),
       assert(topObstruction >= 0);

  final double bottomObstruction;
  final double topObstruction;

  /// Covered bottom extent, or zero when the shell has no obstruction.
  static double bottomObstructionOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CatchFieldVisibilityScope>()
          ?.bottomObstruction ??
      0;

  /// Covered top extent, or zero where the bar stands above the page.
  static double topObstructionOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<CatchFieldVisibilityScope>()
          ?.topObstruction ??
      0;

  @override
  bool updateShouldNotify(CatchFieldVisibilityScope oldWidget) =>
      bottomObstruction != oldWidget.bottomObstruction ||
      topObstruction != oldWidget.topObstruction;
}
