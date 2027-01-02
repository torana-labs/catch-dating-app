import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_metric_section.dart';
import 'package:catch_ui/src/components/catch_option.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The numbers over a list, which also choose what it lists: Booked 34, Asked
/// 3, Waitlist 8, Cancelled 2. One is always chosen.
///
/// It takes two to four, and is the first choice for a list that splits into
/// groups worth counting. More groups, or groups without a count, are chips or
/// go in the Filter of the list's search field. The heading of the list says
/// what is chosen.
///
/// The tiles share the line, and take two where a label would not fit.
class CatchMetricPicker<T> extends StatelessWidget {
  const CatchMetricPicker({
    super.key,
    required this.selected,
    required this.options,
    required this.onChanged,
    required this.label,
  }) : assert(options.length >= 2 && options.length <= 4);

  final T selected;

  /// Each group's name and how many it holds; a count that is not known yet is
  /// a dash.
  final List<CatchOption<T>> options;

  /// Null shows the numbers without letting them choose.
  final ValueChanged<T>? onChanged;

  /// What the numbers choose, for a screen reader: "Show".
  final String label;

  static const _padding = CatchSurfacePadding.sm;

  /// How wide a tile must be to say [label] on one line.
  static double _leastFor(BuildContext context, String label) =>
      CatchText.lineWidth(context, label, CatchTextVariant.labelKicker) +
      _padding.extent * 2;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: CatchMetricSection.fitting(
        least: [
          for (final option in options) _leastFor(context, option.label),
        ].reduce(math.max),
        children: [
          for (final (option, selected, onPress) in [
            for (final option in options)
              (
                option,
                option.value == selected,
                onChanged == null || !option.enabled
                    ? null
                    : () {
                        if (option.value != selected) catchSelectionHaptic();
                        onChanged(option.value);
                      },
              ),
          ])
            Semantics(
              selected: selected,
              button: true,
              enabled: onPress != null,
              label:
                  '${option.semanticLabel ?? option.label} ${option.count ?? '—'}',
              onTap: onPress,
              excludeSemantics: true,
              // An ink outline marks the one listed.
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: CatchSurface.tileCornersOf(context),
                  border: selected
                      ? Border.all(
                          color: CatchTokens.of(context).ink,
                          width: CatchStroke.selected,
                        )
                      : null,
                ),
                child: CatchSurface(
                  key: ValueKey<(String, T)>(('catch_metric', option.value)),
                  padding: _padding,
                  onPress: onPress,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    // Beside a label of two lines, the numbers still line up.
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    mainAxisSize: MainAxisSize.min,
                    spacing: CatchSpacing.s1,
                    children: [
                      CatchText(
                        option.label,
                        variant: CatchTextVariant.labelKicker,
                        tone: selected
                            ? CatchTextTone.primary
                            : CatchTextTone.secondary,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: CatchText(
                          '${option.count ?? '—'}',
                          variant: CatchTextVariant.displayTitle,
                          numeric: true,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
