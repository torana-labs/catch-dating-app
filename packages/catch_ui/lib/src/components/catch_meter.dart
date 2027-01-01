import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// progress: a bar. segments: equal steps (step 4 of 5). stack: shares of a
/// whole, each in its own colour, with a legend. `@catch/web-ui` also has a
/// cap, a bar with a limit mark.
enum CatchMeterVariant { progress, segments, stack }

/// The track's thickness: 6 or 8.
enum CatchMeterSize {
  md(CatchStroke.meterMd),
  lg(CatchStroke.meterLg);

  const CatchMeterSize(this.extent);

  final double extent;
}

/// The fill of a progress or segments meter. [format] takes the nearest
/// root's format, then run.
enum CatchMeterColor { ink, format, warning }

/// What a stack's legend says beside each share: its percentage of the whole
/// or its own count. none draws no legend, for bars that share one.
enum CatchMeterMode { percent, count, none }

/// One share of a [CatchMeterVariant.stack] meter.
@immutable
class CatchMeterPart {
  const CatchMeterPart({
    required this.label,
    required this.value,
    this.color = CatchMeterPartColor.ink,
  }) : assert(value >= 0);

  /// The legend's name for this share, such as "Instagram bio".
  final String label;
  final num value;
  final CatchMeterPartColor color;
}

/// A stack part's colour: ink, the muted track, indigo or a format.
enum CatchMeterPartColor {
  ink,
  muted,
  indigo,
  run,
  dinner,
  games,
  courts,
  nightsOut;

  CatchFormat? get format => switch (this) {
    run => CatchFormat.run,
    dinner => CatchFormat.dinner,
    games => CatchFormat.games,
    courts => CatchFormat.courts,
    nightsOut => CatchFormat.nightsOut,
    ink || muted || indigo => null,
  };
}

/// Progress, steps and shares on a rounded track: the system Meter.
///
/// The track takes its colour from what the meter sits on: the track token on
/// the ground, the nested block inside a tile, translucent white inside a
/// format colour, where the fill turns ink. Fills ease when the value changes
/// and hold still under reduced motion. [label] is read aloud, and shown above
/// the track when [showLabel] is true. A stack meter draws its parts in order
/// with a legend of each share as a whole percentage, or as [legend] says.
class CatchMeter extends StatelessWidget {
  const CatchMeter({
    super.key,
    required this.value,
    required this.label,
    this.max = 100,
    this.variant = CatchMeterVariant.progress,
    this.size = CatchMeterSize.md,
    this.color = CatchMeterColor.ink,
    this.showLabel = false,
    this.parts = const <CatchMeterPart>[],
    this.legend = CatchMeterMode.percent,
  }) : assert(max > 0),
       assert(
         variant != CatchMeterVariant.stack ||
             parts != const <CatchMeterPart>[],
       );

  /// From 0 to [max]. A segments meter fills this many whole steps.
  final num value;
  final num max;
  final CatchMeterVariant variant;
  final CatchMeterSize size;
  final CatchMeterColor color;
  final String label;
  final bool showLabel;

  /// Stack only: the shares, in order.
  final List<CatchMeterPart> parts;

  /// Stack only: what the legend says of each share.
  final CatchMeterMode legend;

  /// The stack's own thickness, wider than a progress track.
  static const double stackExtent = CatchSpacing.s3;

  /// The gap between stack parts.
  static const double _partGap = CatchSpacing.micro3;

  /// A legend key's diameter.
  static const double keyExtent = CatchSpacing.micro10;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final scopeFormat = CatchRootScope.maybeOf(context)?.format;
    final onColour = ground == CatchGround.colour;
    final track = switch (ground) {
      CatchGround.tile || CatchGround.nested => t.nested,
      CatchGround.colour => CatchTokens.editorialWhite.withValues(
        alpha: GeneratedCatchOpacityTokens.onColour,
      ),
      _ => t.track,
    };
    final fill = onColour
        ? CatchTokens.editorialBlack
        : switch (color) {
            CatchMeterColor.ink => t.primary,
            CatchMeterColor.format => (scopeFormat ?? CatchFormat.run).accent,
            CatchMeterColor.warning => t.formatGames,
          };
    final duration =
        (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
            (CatchRootScope.maybeOf(context)?.reducedMotion ?? false)
        ? Duration.zero
        : GeneratedCatchDurationTokens.slow;
    final radius = BorderRadius.circular(CatchRadius.pill);
    final fraction = (value / max).clamp(0, 1).toDouble();

    final Widget body;
    final String semanticValue;
    switch (variant) {
      case CatchMeterVariant.stack:
        final total = parts.fold<num>(0, (sum, part) => sum + part.value);
        int percent(CatchMeterPart part) =>
            total <= 0 ? 0 : (part.value / total * 100).round();
        Color partColor(CatchMeterPartColor part) => switch (part) {
          CatchMeterPartColor.ink => t.ink,
          // The track is one step off the tile's own grey, so a share drawn
          // in it would vanish there.
          CatchMeterPartColor.muted => switch (ground) {
            CatchGround.tile || CatchGround.nested => t.switchOff,
            _ => t.track,
          },
          CatchMeterPartColor.indigo => t.indigo,
          _ => part.format!.accent,
        };
        String share(CatchMeterPart part) => switch (legend) {
          CatchMeterMode.percent => '${percent(part)}%',
          CatchMeterMode.count || CatchMeterMode.none => '${part.value}',
        };
        semanticValue = [
          for (final part in parts) '${part.label} ${share(part)}',
        ].join(', ');
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: CatchSpacing.s2,
          children: [
            ClipRRect(
              borderRadius: radius,
              child: SizedBox(
                height: stackExtent,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _partGap,
                  children: [
                    for (final part in parts)
                      if (part.value > 0)
                        Expanded(
                          flex: (part.value * 1000).round(),
                          child: ColoredBox(color: partColor(part.color)),
                        ),
                    if (total <= 0) Expanded(child: ColoredBox(color: track)),
                  ],
                ),
              ),
            ),
            if (legend != CatchMeterMode.none)
              Wrap(
                spacing: CatchSpacing.s4,
                runSpacing: CatchSpacing.micro6,
                children: [
                  for (final part in parts)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: CatchSpacing.micro6,
                      children: [
                        SizedBox.square(
                          dimension: keyExtent,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: partColor(part.color),
                            ),
                          ),
                        ),
                        CatchText(
                          '${part.label} · ${share(part)}',
                          variant: CatchTextVariant.labelAction,
                          tone: CatchTextTone.secondary,
                        ),
                      ],
                    ),
                ],
              ),
          ],
        );
      case CatchMeterVariant.segments:
        final steps = max.round();
        semanticValue = '$value / $max';
        body = Row(
          spacing: CatchSpacing.s1,
          children: [
            for (var step = 0; step < steps; step++)
              Expanded(
                child: AnimatedContainer(
                  duration: duration,
                  height: size.extent,
                  decoration: BoxDecoration(
                    color: step < value ? fill : track,
                    borderRadius: radius,
                  ),
                ),
              ),
          ],
        );
      case CatchMeterVariant.progress:
        semanticValue = '$value / $max';
        body = ClipRRect(
          borderRadius: radius,
          child: SizedBox(
            height: size.extent,
            width: double.infinity,
            child: ColoredBox(
              color: track,
              child: AnimatedFractionallySizedBox(
                duration: duration,
                curve: GeneratedCatchEasingTokens.standard,
                alignment: AlignmentDirectional.centerStart,
                widthFactor: fraction,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: fill, borderRadius: radius),
                ),
              ),
            ),
          ),
        );
    }

    return Semantics(
      label: label,
      value: semanticValue,
      child: ExcludeSemantics(
        child: showLabel
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: CatchSpacing.micro6,
                children: [
                  CatchText(
                    label,
                    variant: CatchTextVariant.labelKicker,
                    tone: onColour
                        ? CatchTextTone.inherit
                        : CatchTextTone.secondary,
                  ),
                  body,
                ],
              )
            : body,
      ),
    );
  }
}
