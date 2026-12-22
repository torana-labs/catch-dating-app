import 'package:catch_ui/src/components/catch_checkbox_input.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_stepper.dart';
import 'package:catch_ui/src/components/catch_toggle_input.dart';
import 'package:flutter/widgets.dart';

/// The one thing at the end of a [CatchIndexRow], from a closed list of five.
///
/// The caller says what the row ends in; the row draws it and decides the
/// chevron. A row that needs something else at its end gives that thing its
/// own line, or is a different piece.
@immutable
sealed class CatchRowEnd {
  const CatchRowEnd();

  /// Nothing: the row is not tappable.
  const factory CatchRowEnd.none() = CatchRowEndNone;

  /// Tapping the row opens something. Always a chevron, never a button.
  const factory CatchRowEnd.opens() = CatchRowEndOpens;

  /// A short value: a count, an amount, a time. A chevron follows it when the
  /// row also opens. A null or empty [text] leaves the chevron alone.
  const factory CatchRowEnd.value(
    String? text, {
    CatchIndexRowTone tone,
    String? detail,
    CatchIndexRowTone detailTone,
  }) = CatchRowEndValue;

  /// A status badge as the value.
  const factory CatchRowEnd.valueBadge(CatchIndexRowBadge badge) =
      CatchRowEndValue.badge;

  /// One quiet chip for something other than opening the row: check in, let
  /// in, collect. The row may still open on tap; it then shows no chevron.
  const factory CatchRowEnd.action({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    String? semanticLabel,
  }) = CatchRowEndAction;

  /// A switch, checkbox or stepper.
  const factory CatchRowEnd.control(Widget control) = CatchRowEndControl;
}

final class CatchRowEndNone extends CatchRowEnd {
  const CatchRowEndNone();
}

final class CatchRowEndOpens extends CatchRowEnd {
  const CatchRowEndOpens();
}

final class CatchRowEndValue extends CatchRowEnd {
  const CatchRowEndValue(
    this.text, {
    this.tone = CatchIndexRowTone.neutral,
    this.detail,
    this.detailTone = CatchIndexRowTone.neutral,
  }) : badge = null;

  const CatchRowEndValue.badge(CatchIndexRowBadge this.badge)
    : text = null,
      tone = CatchIndexRowTone.neutral,
      detail = null,
      detailTone = CatchIndexRowTone.neutral;

  final String? text;

  /// The value's ink: secondary, or a status color such as "Full" in success.
  final CatchIndexRowTone tone;

  /// A second, smaller line of the same value: a group's size under its time.
  final String? detail;
  final CatchIndexRowTone detailTone;
  final CatchIndexRowBadge? badge;
}

final class CatchRowEndAction extends CatchRowEnd {
  const CatchRowEndAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
  }) : assert(
         label.length <= maxLabelLength,
         "A row action's label is at most 12 characters.",
       );

  /// The longest label the chip takes.
  static const int maxLabelLength = 12;

  final Key? key;
  final String label;

  /// Null disables the chip.
  final VoidCallback? onPressed;

  /// The chip's full words for a screen reader; null reads [label].
  final String? semanticLabel;
}

final class CatchRowEndControl extends CatchRowEnd {
  const CatchRowEndControl(this.control)
    : assert(
        control is CatchToggleInput ||
            control is CatchCheckboxInput ||
            control is CatchStepper,
        "A row's control is a kit switch, checkbox or stepper.",
      );

  final Widget control;
}
