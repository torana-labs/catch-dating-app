import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The seconds left before the reveal, large, with how far the
/// room has come on a meter under them. The number swaps with a fade each
/// second; the meter turns to the warning colour at the last seconds.
class EventSuccessCountdownIndicator extends StatelessWidget {
  const EventSuccessCountdownIndicator({
    super.key,
    required this.seconds,
    required this.progress,
  });

  final int seconds;

  /// From 0 to 1: how much of the countdown has run.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final secondsLabel = l10n
        .eventSuccessEventSuccessLiveRevealWidgetsTextSeconds(seconds: seconds);
    return CatchStack(
      gap: CatchStackGap.g8,
      align: CatchStackAlign.stretch,
      children: [
        CatchStack(
          gap: CatchStackGap.g2,
          align: CatchStackAlign.start,
          children: [
            AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : CatchMotion.fast,
              switchInCurve: CatchMotion.easeOutBackCurve,
              switchOutCurve: CatchMotion.easeInCubicCurve,
              child: CatchText(
                secondsLabel,
                key: ValueKey(seconds),
                variant: CatchTextVariant.displayHero,
                numeric: true,
              ),
            ),
            CatchText(
              l10n.eventSuccessEventSuccessLiveRevealWidgetsTextSeconds3fb8f1,
              variant: CatchTextVariant.labelKicker,
            ),
          ],
        ),
        CatchMeter(
          value: (progress.clamp(0, 1) * 100).toDouble(),
          label: secondsLabel,
          color: seconds <= 3 ? CatchMeterColor.warning : CatchMeterColor.ink,
          size: CatchMeterSize.lg,
        ),
      ],
    );
  }
}
