import 'package:catch_ui/src/components/catch_button.dart';
import 'package:flutter/widgets.dart';

/// Back (or close) at the start of a top bar.
@immutable
class CatchTopBarBack {
  const CatchTopBarBack({this.label, this.onPressed, this.close = false});

  /// The tooltip and screen-reader label; null uses the platform's back or
  /// close label.
  final String? label;

  /// Null goes back the way the page's route says (`CatchWorkspaceBackScope`):
  /// what a page wants unless something inside it closes first.
  final VoidCallback? onPressed;

  /// Draws close instead of back (a moment, a sheet-like flow).
  final bool close;
}

/// Who or what a screen is about, such as the person in a chat: the avatar
/// beside the bar's title, and where a tap on the two goes.
///
/// A phone's floating bar draws the avatar and the title in one capsule, whose
/// round end the avatar fills: always a circle, for a person, an event or a
/// group alike. Any other bar keeps the title, which takes the tap.
@immutable
class CatchTopBarIdentity {
  const CatchTopBarIdentity({
    required this.name,
    this.imageUrl,
    this.label,
    this.onPressed,
  }) : assert(
         onPressed == null || label != null,
         'A title that opens something says what: "View profile".',
       );

  /// Whose initials show without a picture.
  final String name;
  final String? imageUrl;

  /// What a tap opens, for the tooltip and screen readers.
  final String? label;

  /// Null draws the title as plain text.
  final VoidCallback? onPressed;
}

/// A labelled action of a top bar, such as "New event", "Preview" or "Save
/// changes". The bar draws every one the same way; the screen picks only what
/// it says, its status and how it shows on a compact row.
@immutable
class CatchTopBarAction {
  const CatchTopBarAction({
    this.key,
    required this.label,
    this.semanticsLabel,
    this.onPressed,
    this.icon,
    this.status = CatchButtonStatus.idle,
    this.compact = CatchTopBarActionMode.label,
    this.picks = false,
  }) : assert(
         compact != CatchTopBarActionMode.icon || icon != null,
         'An action that always shows as an icon on a compact row needs one.',
       );

  final Key? key;
  final String label;

  /// What a screen reader says where the label alone is not enough, such as
  /// "City, Indore" for "Indore".
  final String? semanticsLabel;

  /// Null disables the action.
  final VoidCallback? onPressed;

  /// The icon a compact row draws in place of the label, never beside it:
  /// always in [CatchTopBarActionMode.icon], otherwise only when the label
  /// and the bar's title do not both fit. Without one the label stays and may
  /// take a second line.
  final IconData? icon;
  final CatchButtonStatus status;

  /// How the bar shows the action on a compact row. A bar whose title would
  /// be cut asks for [CatchTopBarActionMode.icon]; the label becomes the
  /// icon's tooltip and screen-reader label.
  final CatchTopBarActionMode compact;

  /// Whether the label is the current choice and a tap offers the others, such
  /// as a city: a chevron follows it.
  final bool picks;
}

/// How a [CatchTopBarAction] shows on a compact top bar row.
enum CatchTopBarActionMode {
  /// The label, while it fits beside the title.
  label,

  /// The icon, with the label as its tooltip and semantics.
  icon,
}

/// Where a step top bar is in its flow.
@immutable
class CatchTopBarStep {
  const CatchTopBarStep({
    required this.index,
    required this.total,
    required this.label,
  }) : assert(total > 0 && index >= 1 && index <= total);

  /// One-based position of the current step.
  final int index;
  final int total;

  /// The caller's localized position, such as "Step 2 of 5": the context
  /// line, the wide breadcrumb and the meter's screen-reader label.
  final String label;
}
