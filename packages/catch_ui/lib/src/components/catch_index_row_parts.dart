import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The system list row's vertical padding: 10, 12 or 14.
enum CatchIndexRowSize { compact, regular, roomy }

/// The colour of a row's marker dot, status, meta or leading icon tile.
enum CatchIndexRowTone {
  neutral(CatchTextTone.secondary),
  success(CatchTextTone.success),
  warning(CatchTextTone.warning),
  danger(CatchTextTone.danger),
  info(CatchTextTone.info);

  const CatchIndexRowTone(this.textTone);

  /// The ink of a status or a value in this tone.
  final CatchTextTone textTone;
}

/// How a system row's title reads: [unread] in bold, with a coral dot at
/// the end; [done] (a step already run) in the secondary ink at regular
/// weight.
enum CatchIndexRowEmphasis { regular, unread, done }

/// A small badge after a row's title, or under it on a short line: "New".
@immutable
class CatchIndexRowBadge {
  const CatchIndexRowBadge({
    required this.label,
    this.tone = CatchBadgeTone.neutral,
    this.format,
    this.icon,
    this.emphasis = CatchBadgeEmphasis.soft,
    this.dot = false,
  });

  final String label;
  final CatchBadgeTone tone;

  /// Fills the badge with the format colour; wins over [tone].
  final CatchFormat? format;
  final IconData? icon;

  /// Solid draws the tone at full strength, as [CatchBadge.emphasis] does.
  final CatchBadgeEmphasis emphasis;

  /// A leading dot in the label colour.
  final bool dot;
}

/// The day-and-date tile that leads an event row, tinted by its format.
@immutable
class CatchIndexRowDate {
  const CatchIndexRowDate({required this.day, required this.date, this.format});

  /// The caller's short weekday, such as "Sun".
  final String day;

  /// The day of the month, such as "1".
  final String date;

  /// Tints the tile with the format colour; null draws a neutral tile.
  final CatchFormat? format;
}

/// The thin meter under a row's text: how full an event is.
@immutable
class CatchIndexRowProgress {
  const CatchIndexRowProgress({
    required this.value,
    required this.label,
    this.max = 100,
  }) : assert(max > 0);

  final num value;
  final num max;

  /// The meter's screen-reader label, such as "Booked".
  final String label;
}

/// The small button of a row that has not moved to `CatchRowEnd.action`.
@immutable
class CatchIndexRowAction {
  const CatchIndexRowAction({
    required this.label,
    this.onPressed,
    this.variant = CatchIndexRowActionVariant.secondary,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Has no effect: every row action is the same quiet chip. It goes when the
  /// last caller moves to `CatchRowEnd.action`.
  final CatchIndexRowActionVariant variant;
}

/// Retiring with [CatchIndexRowAction.variant].
enum CatchIndexRowActionVariant { secondary, primary }
