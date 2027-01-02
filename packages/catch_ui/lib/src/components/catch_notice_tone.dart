import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:flutter/widgets.dart';

/// What a message means. [status] is the system's info tone, in indigo;
/// [neutral] is the plain grey tile for a note that is neither help nor a
/// warning. Every message takes its colors and its icon from here: a notice in
/// the page, one over it, and the line in the top bar.
enum CatchNoticeTone {
  status,
  success,
  warning,
  danger,
  event,
  neutral;

  /// The pale fill behind the message or its icon, the deep color the icon
  /// takes on it, and the ground the message's buttons then stand on: the fill
  /// is a box of its own, like a tile.
  ///
  /// [neutral] differs from what it sits [on], like a neutral badge: grey on a
  /// white page, white inside a grey box.
  ({Color fill, Color icon, CatchGround ground}) colors(
    CatchTokens t, {
    required CatchGround on,
  }) {
    final tile = on.isNight ? CatchGround.nightTile : CatchGround.tile;
    return switch (this) {
      success => (fill: t.tintMint, icon: t.deepMint, ground: tile),
      warning => (fill: t.tintYellow, icon: t.deepYellow, ground: tile),
      danger => (fill: t.tintCoral, icon: t.deepCoral, ground: tile),
      status || event => (fill: t.tintIndigo, icon: t.deepIndigo, ground: tile),
      neutral when on == tile => (
        fill: t.nested,
        icon: t.ink2,
        ground: CatchGround.nested,
      ),
      neutral => (fill: t.tile, icon: t.ink2, ground: tile),
    };
  }

  /// The icon of a message that names none.
  IconData get icon => switch (this) {
    success => CatchIcons.success,
    warning => CatchIcons.warning,
    danger => CatchIcons.error,
    status || event || neutral => CatchIcons.info,
  };
}

/// A button in a message: "Try again", "Offer places". It says what it does;
/// the notice or the line in the top bar decides how it looks.
@immutable
class CatchNoticeAction {
  const CatchNoticeAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.status = CatchButtonStatus.idle,
  }) : reloads = false;

  /// Reads something again that did not load. A notice with this action shows
  /// a failed read, so the app's frame does not say it a second time.
  const CatchNoticeAction.reload({
    this.key,
    required this.label,
    required this.onPressed,
    this.status = CatchButtonStatus.idle,
  }) : reloads = true;

  final Key? key;
  final String label;

  /// Null while the action can't be taken.
  final VoidCallback? onPressed;

  /// [CatchButtonStatus.loading] while the action runs: a spinner in place of
  /// the label, and no second press.
  final CatchButtonStatus status;

  /// Whether the action reads something again that did not load.
  final bool reloads;
}
