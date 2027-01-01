import 'package:catch_ui/src/components/catch_action_menu.dart';
import 'package:catch_ui/src/components/catch_answer_input.dart';
import 'package:catch_ui/src/components/catch_checkbox_input.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/components/catch_stepper.dart';
import 'package:catch_ui/src/components/catch_toggle_input.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// The one thing at the end of a [CatchIndexRow], from a closed list of six.
///
/// The caller says what the row ends in; the row draws it and decides the
/// chevron. A row that needs something else at its end gives that thing its
/// own line, or is a different piece.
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
  const factory CatchRowEnd.value(
    String? text, {
    CatchIndexRowTone tone,
    String? detail,
    CatchIndexRowTone detailTone,
  }) = CatchRowEndValue;

  /// A status badge as the value.
  const factory CatchRowEnd.valueBadge(CatchIndexRowBadge badge) =
      CatchRowEndValue.badge;

  /// One small button for something other than opening the row: check in, let
  /// in, collect. The row may still open on tap; it then shows no chevron.
  /// While it is being done, [busy] puts a spinner in the label's place.
  const factory CatchRowEnd.action({
    Key? key,
    required String label,
    required VoidCallback? onPressed,
    String? semanticLabel,
    bool busy,
  }) = CatchRowEndAction;

  /// A switch, checkbox or stepper, or one plain icon: a row's own menu, or
  /// the cross that clears it.
  const factory CatchRowEnd.control(Widget control) = CatchRowEndControl;

  /// The answer about the row's person or thing, as a `CatchAnswerInput`: came
  /// or didn't; yes, maybe or no. The buttons sit beside the text, or together
  /// under it.
  static CatchRowEnd answer<T extends Object>({
    required List<CatchOption<T>> options,
    required T? value,
    required ValueChanged<T>? onChanged,
    VoidCallback? onGivenPressed,
    Key Function(T value)? optionKeyBuilder,
  }) => CatchRowEndControl.answer(
    CatchAnswerInput<T>(
      options: options,
      value: value,
      onChanged: onChanged,
      onGivenPressed: onGivenPressed,
      optionKeyBuilder: optionKeyBuilder,
    ),
  );

  /// The ring of one answer to a question, which `CatchChoiceRow` ends in.
  /// Product code builds that row.
  @internal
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
  const CatchRowEndControl(this.control)
    : assert(
        control is CatchToggleInput ||
            control is CatchCheckboxInput ||
            control is CatchStepper ||
            control is CatchActionMenu ||
            control is CatchIconAction,
        "A row's control is a kit switch, checkbox, stepper, menu or icon.",
      );

  const CatchRowEndControl.answer(CatchAnswerInput<Object> input)
    : control = input;

  final Widget control;
}
