import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:flutter/material.dart';

/// One line of the Welcome reel, with copy and colours supplied by the caller.
///
/// Features own localization and animation state. This material owns the
/// type (the native launch mark's exact Archivo setting), the text-scale cap,
/// the full stop's paint, and the row box: a [CatchWelcomeTokens.welcomeReelRowHeight]
/// tall box whose text baseline sits at
/// [CatchWelcomeTokens.welcomeLineBaselineInRow], so every row, `Get` and the
/// launch mark share one baseline grid.
class CatchWelcomeText extends StatelessWidget {
  const CatchWelcomeText({
    super.key,
    required this.text,
    required this.color,
    this.periodColor,
  });

  static const textKey = ValueKey<String>('welcome-line-text');

  /// The line's words, without a closing full stop.
  final String text;

  final Color color;

  /// Paints a closing full stop in this colour; null sets no full stop.
  final Color? periodColor;

  @override
  Widget build(BuildContext context) {
    final style = catchWelcomeTextStyle(color);
    final requestedScale = MediaQuery.textScalerOf(context).scale(1);
    final textScaler = TextScaler.linear(
      requestedScale.clamp(1.0, CatchWelcomeTokens.welcomeReelMaxTextScale),
    );
    final period = periodColor;
    final spoken = period == null ? text : '$text.';

    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: SizedBox(
        height: CatchWelcomeTokens.welcomeReelRowHeight,
        width: double.infinity,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Baseline(
            baseline: CatchWelcomeTokens.welcomeLineBaselineInRow,
            baselineType: TextBaseline.alphabetic,
            child: Text.rich(
              key: textKey,
              TextSpan(
                children: [
                  TextSpan(text: text),
                  if (period != null)
                    TextSpan(
                      text: '.',
                      style: style.copyWith(color: period),
                    ),
                ],
              ),
              style: style,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              textScaler: textScaler,
            ),
          ),
        ),
      ),
    );
  }
}
