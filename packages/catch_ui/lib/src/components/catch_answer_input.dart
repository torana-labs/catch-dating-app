import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The answer to one question about one person or thing: Yes, Maybe or No; Came
/// or Didn't come. Two to four buttons of one width stand side by side, and the
/// given answer is filled.
///
/// A list row takes the same options as its end, `CatchRowEnd.answer`. A chip
/// filters a list or picks several, and a segmented control switches views.
///
/// Where the buttons get a fixed width, such as in a `CatchControlField`, they
/// share it. Labels that don't fit side by side go two to a line, and one to a
/// line where even that would cut a word.
class CatchAnswerInput<T extends Object> extends StatelessWidget {
  const CatchAnswerInput({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onGivenPressed,
    this.optionKeyBuilder,
  }) : _reactions = false;

  /// A reaction to one message: up to six emoji, each as wide as it needs, and
  /// the reader's own filled. They flow onto the next line.
  const CatchAnswerInput.reactions({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onGivenPressed,
    this.optionKeyBuilder,
  }) : _reactions = true;

  final bool _reactions;

  /// The answers. An option's `semanticLabel` is what a screen reader says,
  /// such as "Put Asha in Maybe" for "Maybe".
  final List<CatchOption<T>> options;

  /// The given answer, or null while there is none.
  final T? value;

  /// Called with an answer that is not given yet. Null locks the buttons: the
  /// given answer stays clear and the others fade.
  final ValueChanged<T>? onChanged;

  /// What pressing the given answer again does: take it back, or send it once
  /// more after a failed save. Null, the usual case, does nothing.
  final VoidCallback? onGivenPressed;

  /// The key of an option's button.
  final Key Function(T value)? optionKeyBuilder;

  /// From this text size a label takes a second line before the buttons go one
  /// to a line.
  static const double _wrapTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    assert(
      _reactions
          ? options.length <= 6
          : options.length >= 2 && options.length <= 4,
      'A question has two to four answers; more are a CatchChoiceField.',
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wraps =
            MediaQuery.textScalerOf(context).scale(CatchSpacing.s4) >
            CatchSpacing.s4 * _wrapTextScale;
        const gap = CatchSpacing.s2;
        // 8 at each side of a label; 4 above and below it.
        const edges = CatchSpacing.s4;
        double widest(Iterable<String> texts) => texts
            .map((text) => _labelSize(context, text).width)
            .reduce(math.max);
        final label = widest(options.map((option) => option.label));
        final word = wraps
            ? widest(options.expand((option) => option.label.split(' ')))
            : label;
        final full = constraints.maxWidth;
        double share(int count) => (full - gap * (count - 1)) / count;
        final perLine = label + edges <= share(options.length)
            ? options.length
            : word + edges <= share(2)
            ? 2
            : 1;
        double natural(double label) => math.max(
          CatchPlatformTokens.minimumInteractiveExtent,
          label + CatchButtonTokens.rowPaddingX * 2,
        );
        final width = _reactions
            ? full
            : constraints.hasTightWidth
            ? share(perLine)
            : math.min(natural(label), share(perLine));
        final faceHeight = !wraps
            ? CatchButtonTokens.rowHeight
            : options
                  .map(
                    (option) =>
                        _labelSize(
                          context,
                          option.label,
                          maxWidth: width - edges,
                        ).height +
                        CatchSpacing.s2,
                  )
                  .fold(CatchButtonTokens.rowHeight, math.max);
        // Lines stand as far apart as the buttons in one: the clear part of the
        // tap areas counts toward that.
        final slack = math.max(
          0.0,
          CatchPlatformTokens.minimumInteractiveExtent - faceHeight,
        );
        // A press beside a button must not reach a row that opens on tap.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () {},
          child: Wrap(
            spacing: gap,
            runSpacing: math.max(0, gap - slack),
            children: [
              for (final option in options)
                SizedBox(
                  width: _reactions
                      ? natural(_labelSize(context, option.label).width)
                      : width,
                  child: Semantics(
                    container: true,
                    button: true,
                    enabled: onChanged != null && option.enabled,
                    selected: option.value == value,
                    label: option.semanticLabel ?? option.label,
                    onTap: _press(option),
                    excludeSemantics: true,
                    child: CatchButton.answer(
                      key: optionKeyBuilder?.call(option.value),
                      label: option.label,
                      chosen: option.value == value,
                      faceHeight: faceHeight,
                      onPressed: _press(option),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// A label's size at the reader's text size, wrapped at [maxWidth]. It reads
  /// in the role a row button's label has.
  static Size _labelSize(
    BuildContext context,
    String label, {
    double maxWidth = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: CatchTextVariant.labelAction.style(
          CatchRootScope.sizeClassOf(context),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: maxWidth);
    final size = Size(painter.width.ceilToDouble(), painter.height);
    painter.dispose();
    return size;
  }

  VoidCallback? _press(CatchOption<T> option) {
    final onChanged = this.onChanged;
    if (onChanged == null || !option.enabled) return null;
    return option.value == value
        ? onGivenPressed
        : () {
            catchSelectionHaptic();
            onChanged(option.value);
          };
  }
}
