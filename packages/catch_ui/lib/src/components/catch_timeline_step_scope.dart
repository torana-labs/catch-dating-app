import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:flutter/widgets.dart';

/// Marks its child as one step of a timeline, so the [CatchIndexRow] inside
/// lines its marker up with its title and, when [joinsNext], draws the 2 px
/// line from its marker down to the next step's. A timeline `CatchSection`
/// puts one on every row; the row places the line from its own time, density
/// and title size, so the line joins the markers even when a feature widget
/// wraps the row.
class CatchTimelineStepScope extends InheritedWidget {
  const CatchTimelineStepScope({
    super.key,
    required this.joinsNext,
    required super.child,
  });

  /// Whether a line runs on from this step to the next one.
  final bool joinsNext;

  /// Whether a line runs on from the nearest step, or null outside a
  /// timeline.
  static bool? joinsNextOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CatchTimelineStepScope>()
      ?.joinsNext;

  @override
  bool updateShouldNotify(CatchTimelineStepScope oldWidget) =>
      joinsNext != oldWidget.joinsNext;
}
