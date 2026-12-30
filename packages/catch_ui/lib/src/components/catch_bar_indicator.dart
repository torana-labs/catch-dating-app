import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// One bar of a [CatchBarIndicator.chart]: a week, a day.
@immutable
class CatchBarIndicatorBar {
  const CatchBarIndicatorBar({
    required this.label,
    required this.value,
    this.valueLabel,
    this.partial = false,
  }) : assert(value >= 0);

  /// The caller's label under the bar, such as "27 Oct".
  final String label;
  final num value;

  /// The value as it prints above the bar, such as "₹6.1L"; null prints
  /// [value] itself.
  final String? valueLabel;

  String get _valueText => valueLabel ?? '$value';

  /// A period still filling (this week): drawn as an outlined track.
  final bool partial;
}

/// The system BarChart: simple bars on one scale
/// with each value above its bar and its label beneath, the running period
/// outlined, read aloud as one image through [label].
class CatchBarIndicator extends StatelessWidget {
  /// The system BarChart: [bars] on one scale in a plot [height] tall.
  const CatchBarIndicator.chart({
    super.key,
    required this.bars,
    required this.label,
    this.height = chartHeight,
  }) : assert(height > _chartValueBand);

  /// The chart's default plot height.
  static const double chartHeight =
      GeneratedCatchSpacingTokens.s28 + CatchSpacing.s2;

  /// The plot space each column keeps for the value above its bar.
  static const double _chartValueBand = CatchSpacing.s6;

  final List<CatchBarIndicatorBar> bars;

  /// The chart's spoken description: what the bars count.
  final String label;

  /// The chart's plot height.
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final top = bars.fold<num>(
      1,
      (high, bar) => bar.value > high ? bar.value : high,
    );
    final duration = MediaQuery.maybeOf(context)?.disableAnimations ?? false
        ? Duration.zero
        : GeneratedCatchDurationTokens.slow;
    // The value label above each bar grows with the text scale, so the band
    // reserved for it does too; at 1x it is [_chartValueBand].
    final band = MediaQuery.textScalerOf(context).scale(_chartValueBand);
    final barRoom = math.max(0, height - band);
    final spoken = [
      for (final bar in bars) '${bar.label} ${bar._valueText}',
    ].join('; ');
    return Semantics(
      label: '$label: $spoken',
      image: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: CatchSpacing.s2,
          children: [
            SizedBox(
              height: height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: CatchSpacing.s3,
                children: [
                  for (final bar in bars)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: CatchSpacing.micro6,
                        children: [
                          // A value too wide for its bar shrinks: cut short,
                          // it would read as another number.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: CatchText(
                              bar._valueText,
                              variant: CatchTextVariant.labelAction,
                              numeric: true,
                              maxLines: 1,
                            ),
                          ),
                          AnimatedContainer(
                            duration: duration,
                            curve: GeneratedCatchEasingTokens.standard,
                            width: double.infinity,
                            height: bar.value / top * barRoom,
                            decoration: BoxDecoration(
                              color: bar.partial ? t.track : t.ink,
                              border: bar.partial
                                  ? Border.all(
                                      color: t.controlLine,
                                      width: CatchStroke.emphasis,
                                    )
                                  : null,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(CatchRadius.sm),
                                bottom: Radius.circular(CatchRadius.xs),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            // A label wider than its bar wraps between its words ("27" over
            // "Oct"), so a narrow phone or large text never cuts the day.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CatchSpacing.s3,
              children: [
                for (final bar in bars)
                  Expanded(
                    child: CatchText(
                      bar.label,
                      variant: CatchTextVariant.labelAction,
                      tone: CatchTextTone.secondary,
                      align: TextAlign.center,
                      fitWords: true,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
