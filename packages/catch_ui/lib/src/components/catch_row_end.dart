// catch_ui: export show CatchRowEndAction, CatchRowEndAnswer, CatchRowEndButtons
import 'package:catch_ui/src/components/catch_answer_input.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:flutter/widgets.dart';

/// The one thing at the end of a row, from a closed list. The row by its job
/// (a link, a fact, a person…) picks it; product code only sees the buttons of
/// [CatchRowEndButtons].
@immutable
sealed class CatchRowEnd {
  const CatchRowEnd();

  /// Nothing: the row is not tappable.
  const factory CatchRowEnd.none() = CatchRowEndNone;

  /// Tapping the row opens something. Always a chevron, never a button. While
  /// it opens, [busy] turns the chevron into a spinner.
  const factory CatchRowEnd.opens({bool busy}) = CatchRowEndOpens;

  /// A short value: a count, an amount, a time. A chevron follows it when the
  /// row also opens. A null or empty [text] leaves the chevron alone.
  const factory CatchRowEnd.value(String? text, {CatchIndexRowTone tone}) =
      CatchRowEndValue;

  /// A switch, a checkbox or a stepper.
  const factory CatchRowEnd.control(CatchRowControl control) =
      CatchRowEndControl;

  /// The ring of one answer to a question.
  const factory CatchRowEnd.ring({required bool chosen}) = CatchRowEndRing;
}

final class CatchRowEndNone extends CatchRowEnd {
  const CatchRowEndNone();
}

final class CatchRowEndOpens extends CatchRowEnd {
  const CatchRowEndOpens({this.busy = false});

  final bool busy;
}

final class CatchRowEndValue extends CatchRowEnd {
  const CatchRowEndValue(this.text, {this.tone = CatchIndexRowTone.neutral});

  final String? text;

  /// The value's ink: secondary, or a status color such as "Full" in success.
  final CatchIndexRowTone tone;
}

/// What a person's row may end in to do something about them: one button, or
/// the answers to one question.
sealed class CatchRowEndButtons implements CatchRowEnd {}

/// The answer about the row's person: came or didn't; yes, maybe or no. The
/// buttons sit beside the text, or together under it.
final class CatchRowEndAnswer<T extends Object> extends CatchRowEndControl
    implements CatchRowEndButtons {
  CatchRowEndAnswer({
    required List<CatchOption<T>> options,
    required T? value,
    required ValueChanged<T>? onChanged,
    VoidCallback? onGivenPressed,
    Key Function(T value)? optionKeyBuilder,
  }) : super(
         CatchAnswerInput<T>(
           options: options,
           value: value,
           onChanged: onChanged,
           onGivenPressed: onGivenPressed,
           optionKeyBuilder: optionKeyBuilder,
         ),
       );
}

/// One small button for something other than opening the row: check in, let in,
/// collect. The row may still open on tap; it then shows no chevron.
final class CatchRowEndAction extends CatchRowEnd
    implements CatchRowEndButtons {
  const CatchRowEndAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.busy = false,
  }) : assert(
         label.length <= maxLabelLength,
         "A row action's label is at most 12 characters.",
       );

  /// The longest label the button takes.
  static const int maxLabelLength = 12;

  final Key? key;
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// The button's full words for a screen reader; null reads [label].
  final String? semanticLabel;

  /// It is being done: the button keeps its size and takes no taps, and the
  /// rest of the row stays as it is.
  final bool busy;
}

final class CatchRowEndRing extends CatchRowEnd {
  const CatchRowEndRing({required this.chosen});

  final bool chosen;
}

final class CatchRowEndControl extends CatchRowEnd {
  const CatchRowEndControl(this.control);

  final CatchRowControl control;
}
