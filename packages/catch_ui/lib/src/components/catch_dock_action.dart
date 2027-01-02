import 'package:flutter/widgets.dart';

/// How the primary dock action is filled: [primary] ink, or [accent] the
/// event colour of the nearest CatchRoot (games when it has none), for the
/// one moment that belongs to the format (reveal the tables). [quiet] is for one
/// that is no main action: words without a box even where the others have one,
/// for what should not invite, such as Disconnect or Cancel membership.
enum CatchDockActionEmphasis { primary, accent, quiet }

/// One action at the foot of a page (`CatchDock`) or of a sheet
/// (`CatchSheet`), or one of two beside each other (`CatchActionRow`).
@immutable
class CatchDockAction {
  const CatchDockAction({
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.emphasis = CatchDockActionEmphasis.primary,
    this.destructive = false,
    this.opens = false,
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

  final CatchDockActionEmphasis emphasis;

  /// The secondary action only: it deletes or removes something, so its text
  /// is in the danger ink.
  final bool destructive;

  /// It leaves the app: the open-out arrow follows its words.
  final bool opens;

  /// The action's button, for tests and analytics.
  final Key? key;
}
