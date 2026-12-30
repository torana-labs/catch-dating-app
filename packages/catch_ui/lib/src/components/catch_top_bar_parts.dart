import 'package:catch_ui/src/components/catch_avatar_variant.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:flutter/widgets.dart';

/// Back (or close) at the start of a top bar.
@immutable
class CatchTopBarBack {
  const CatchTopBarBack({this.label, this.onPressed, this.close = false});

  /// The tooltip and screen-reader label; null uses the platform's back or
  /// close label.
  final String? label;

  /// Null pops the nearest navigator.
  final VoidCallback? onPressed;

  /// Draws close instead of back (a moment, a sheet-like flow).
  final bool close;
}

/// Who or what a screen is about, such as the person in a chat: the avatar
/// beside the bar's title, and where a tap on the two goes.
///
/// A phone's floating bar draws the avatar and the title in one capsule. Any
/// other bar keeps the title, which takes the tap.
@immutable
class CatchTopBarIdentity {
  const CatchTopBarIdentity({
    required this.name,
    this.imageUrl,
    this.shape = CatchAvatarVariant.circle,
    this.label,
    this.onPressed,
  }) : assert(
         onPressed == null || label != null,
         'A title that opens something says what: "View profile".',
       );

  /// Whose initials show without a picture.
  final String name;
  final String? imageUrl;

  /// A circle for a person, a square for an event or a group.
  final CatchAvatarVariant shape;

  /// What a tap opens, for the tooltip and screen readers.
  final String? label;

  /// Null draws the title as plain text.
  final VoidCallback? onPressed;
}

/// The one text action at the end of a top bar: "Reset", "Preview", "Save".
@immutable
class CatchTopBarAction {
  const CatchTopBarAction({required this.label, this.onPressed});

  final String label;

  /// Null disables the action.
  final VoidCallback? onPressed;
}

/// The one main action of a top bar, such as "New event" or "Save changes".
/// On a phone's tab and pushed pages it is the bar's one solid button; anywhere
/// else it is plain ink text. The screen picks only its label, status and how
/// it shows on a compact row.
@immutable
class CatchTopBarButton {
  const CatchTopBarButton({
    this.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.status = CatchButtonStatus.idle,
    this.compact = CatchTopBarButtonMode.button,
  }) : assert(
         compact != CatchTopBarButtonMode.icon || icon != null,
         'A button that always shows as a glyph on a compact row needs one.',
       );

  final Key? key;
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// The glyph a compact row draws in place of the label, never beside it:
  /// always in [CatchTopBarButtonMode.icon], otherwise only when the label
  /// and the bar's title do not both fit. Without one the label stays and may
  /// take a second line.
  final IconData? icon;
  final CatchButtonStatus status;

  /// How the bar shows the button on a compact row. A bar whose title would
  /// be cut asks for [CatchTopBarButtonMode.icon]; the label becomes the
  /// icon's tooltip and screen-reader label.
  final CatchTopBarButtonMode compact;
}

/// How a [CatchTopBarButton] shows on a compact top bar row.
enum CatchTopBarButtonMode {
  /// The label, as text, while it fits beside the title.
  button,

  /// The bar's toolbar glyph, with the label as its tooltip and semantics.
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
