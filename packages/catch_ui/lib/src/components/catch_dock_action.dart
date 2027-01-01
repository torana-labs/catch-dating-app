import 'package:flutter/widgets.dart';

/// How the primary dock action is filled: [primary] ink, or [accent] the
/// event colour of the nearest CatchRoot (games when it has none), for the
/// one moment that belongs to the format (reveal the tables).
enum CatchDockActionEmphasis { primary, accent }

/// One action at the foot of a page (`CatchDock`) or of a sheet
/// (`CatchSheet`).
@immutable
class CatchDockAction {
  const CatchDockAction({
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.emphasis = CatchDockActionEmphasis.primary,
    this.accentColor,
    this.destructive = false,
    this.key,
  });

  final String label;

  /// Null disables the action.
  final VoidCallback? onPressed;

  /// [onPressed], or nothing at all while another action is being done: the
  /// button keeps its look, and no finger or key starts a second one.
  VoidCallback? pressedWhile(bool otherRuns) =>
      otherRuns && onPressed != null ? () {} : onPressed;

  /// A leading icon.
  final IconData? icon;

  /// It is being done: its spinner takes the label's place, and what stands
  /// beside it waits.
  final bool loading;

  /// The primary action only.
  final CatchDockActionEmphasis emphasis;

  /// The primary action only: a fill the caller resolved, such as an event's
  /// activity colour, in place of [emphasis].
  final Color? accentColor;

  /// The secondary action only: it deletes or removes something, so its text
  /// is in the danger ink.
  final bool destructive;

  /// The action's button, for tests and analytics.
  final Key? key;
}
