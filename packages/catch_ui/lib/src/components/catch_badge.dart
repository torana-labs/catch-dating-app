import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_dashed_outline_painter.dart';
import 'package:catch_ui/src/primitives/catch_status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// What a badge means. [info] is indigo and [social] pink, as in the system.
enum CatchBadgeTone { neutral, success, warning, danger, info, social }

/// How strongly a badge shows. [soft] is the pale tint. [solid] is the tone at
/// full strength (ink for neutral), and shows on a photo too. [outline] has no
/// fill and a dashed edge, for something still waiting (no reply yet).
enum CatchBadgeEmphasis { soft, solid, outline }

enum _CatchBadgeRecipe { standard, live, optional }

/// A few words of status on a pale pill, 22 tall (`docs/ui_rules.md` R8).
///
/// Say what the badge means with a [tone]; the badge picks its own colors. A
/// neutral badge takes its fill from what it sits on, so it shows on a page, in
/// a grey box and on a format color. Dates, times and sentences are text beside
/// the title, not a badge.
class CatchBadge extends StatelessWidget {
  const CatchBadge({
    super.key,
    required this.label,
    this.tone = CatchBadgeTone.neutral,
    this.emphasis = CatchBadgeEmphasis.soft,
    this.format,
    this.icon,
    this.dot = false,
    this.semanticLabel,
  }) : _recipe = _CatchBadgeRecipe.standard;

  /// Something that is happening now: filled, with a dot that pulses.
  const CatchBadge.live({super.key, required this.label})
    : tone = CatchBadgeTone.neutral,
      emphasis = CatchBadgeEmphasis.solid,
      format = null,
      icon = null,
      dot = false,
      semanticLabel = null,
      _recipe = _CatchBadgeRecipe.live;

  /// Compact optional-field annotation with the field's validation feedback.
  const CatchBadge.optional({
    super.key,
    required this.label,
    bool hasError = false,
  }) : tone = hasError ? CatchBadgeTone.danger : CatchBadgeTone.neutral,
       emphasis = CatchBadgeEmphasis.soft,
       format = null,
       icon = null,
       dot = false,
       semanticLabel = null,
       _recipe = _CatchBadgeRecipe.optional;

  /// The width [CatchBadge.live] takes at the reader's text size.
  static double liveWidthOf(BuildContext context, String label) {
    const metrics = _BadgeMetrics.standard;
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: metrics.textStyle(context, CatchTokens.of(context).ink),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width =
        painter.width.ceilToDouble() +
        metrics.padding.horizontal +
        _BadgeMetrics.dotSize +
        _BadgeMetrics.gap;
    painter.dispose();
    return width;
  }

  /// Three words at most, in sentence case.
  final String label;
  final CatchBadgeTone tone;
  final CatchBadgeEmphasis emphasis;

  /// The event color that fills the badge; wins over [tone].
  final CatchFormat? format;
  final IconData? icon;

  /// A leading dot in the label color: Live, Connected, Taking answers.
  final bool dot;

  /// Read aloud in place of a terse [label]: "No reply yet" for "?".
  final String? semanticLabel;
  final _CatchBadgeRecipe _recipe;

  @override
  Widget build(BuildContext context) {
    final palette = _BadgePalette.of(
      context,
      tone: tone,
      emphasis: emphasis,
      recipe: _recipe,
      // The live badge takes the night's format color, as the system top bar
      // draws it; outside a format it keeps the primary fill.
      format:
          format ??
          (_recipe == _CatchBadgeRecipe.live
              ? CatchRootScope.maybeOf(context)?.format
              : null),
    );
    final metrics = _recipe == _CatchBadgeRecipe.optional
        ? _BadgeMetrics.optional
        : _BadgeMetrics.standard;
    final outline =
        _recipe == _CatchBadgeRecipe.standard &&
        emphasis == CatchBadgeEmphasis.outline;

    final badge = LayoutBuilder(
      builder: (context, constraints) {
        final labelWidget = Text(
          label,
          maxLines: metrics.singleLine ? 1 : null,
          overflow: metrics.singleLine
              ? TextOverflow.ellipsis
              : TextOverflow.visible,
          style: metrics.textStyle(context, palette.ink),
        );
        final content = ConstrainedBox(
          constraints: BoxConstraints(minHeight: metrics.minHeight),
          child: Padding(
            padding: metrics.padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_recipe == _CatchBadgeRecipe.live) ...[
                  CatchStatusIndicator(
                    color: palette.ink,
                    size: _BadgeMetrics.dotSize,
                  ),
                  const SizedBox(width: _BadgeMetrics.gap),
                ] else if (dot) ...[
                  SizedBox.square(
                    dimension: _BadgeMetrics.dotSize,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.ink,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: _BadgeMetrics.gap),
                ],
                if (icon != null) ...[
                  Icon(icon, size: CatchIconSize.badge, color: palette.ink),
                  const SizedBox(width: _BadgeMetrics.gap),
                ],
                if (constraints.hasBoundedWidth)
                  Flexible(child: labelWidget)
                else
                  labelWidget,
              ],
            ),
          ),
        );
        final radius = BorderRadius.circular(metrics.radius);
        return outline
            ? CustomPaint(
                foregroundPainter: CatchDashedOutlinePainter(
                  color: CatchTokens.of(context).ink3,
                  radius: radius,
                ),
                child: content,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.fill,
                  borderRadius: radius,
                ),
                child: content,
              );
      },
    );
    final semanticLabel = this.semanticLabel;
    if (semanticLabel == null) return badge;
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: badge,
    );
  }
}

class _BadgeMetrics {
  const _BadgeMetrics._({
    required this.padding,
    required this.minHeight,
    required this.radius,
    required this.singleLine,
    required this.textStyle,
  });

  /// 22 tall at the standard text size, and taller with larger text.
  static const standard = _BadgeMetrics._(
    padding: EdgeInsets.symmetric(
      horizontal: CatchSpacing.micro10,
      vertical: CatchSpacing.micro3,
    ),
    minHeight: GeneratedCatchSizeTokens.badgeSm,
    radius: CatchRadius.pill,
    singleLine: true,
    textStyle: _standardText,
  );

  static const optional = _BadgeMetrics._(
    padding: EdgeInsets.symmetric(
      horizontal: CatchSpacing.micro6,
      vertical: CatchSpacing.micro2,
    ),
    minHeight: 0,
    radius: CatchRadius.sm,
    singleLine: false,
    textStyle: _optionalText,
  );

  static const double gap = CatchSpacing.s1;
  static const double dotSize = CatchSpacing.micro6;

  final EdgeInsets padding;
  final double minHeight;
  final double radius;
  final bool singleLine;
  final TextStyle Function(BuildContext context, Color color) textStyle;

  static TextStyle _standardText(BuildContext context, Color color) =>
      CatchTextStyles.badge(context, color: color);

  static TextStyle _optionalText(BuildContext context, Color color) =>
      CatchTextStyles.supporting(
        context,
        color: color,
      ).copyWith(fontWeight: FontWeight.w600);
}

class _BadgePalette {
  const _BadgePalette(this.fill, this.ink);

  final Color fill;
  final Color ink;

  static _BadgePalette of(
    BuildContext context, {
    required CatchBadgeTone tone,
    required CatchBadgeEmphasis emphasis,
    required _CatchBadgeRecipe recipe,
    required CatchFormat? format,
  }) {
    final t = CatchTokens.of(context);
    if (recipe == _CatchBadgeRecipe.optional) {
      final error = tone == CatchBadgeTone.danger;
      return _BadgePalette(
        error ? t.tintCoral : t.raised,
        error ? t.deepCoral : t.ink2,
      );
    }
    if (emphasis == CatchBadgeEmphasis.outline) {
      // The system's waiting badge: no fill, ink2, under a dashed ink3 edge.
      return _BadgePalette(Colors.transparent, t.ink2);
    }
    if (format != null) return _BadgePalette(format.accent, format.ink);
    if (emphasis == CatchBadgeEmphasis.solid) {
      // The system's solid badge: the tone at full strength, ink on color.
      return switch (tone) {
        CatchBadgeTone.neutral => _BadgePalette(t.primary, t.primaryInk),
        CatchBadgeTone.success => _BadgePalette(
          t.formatCourts,
          CatchTokens.editorialBlack,
        ),
        CatchBadgeTone.warning => _BadgePalette(
          t.formatGames,
          CatchTokens.editorialBlack,
        ),
        CatchBadgeTone.danger => _BadgePalette(
          t.formatRun,
          CatchTokens.editorialBlack,
        ),
        CatchBadgeTone.info => _BadgePalette(
          t.indigo,
          CatchTokens.editorialBlack,
        ),
        CatchBadgeTone.social => _BadgePalette(
          t.formatDinner,
          CatchTokens.editorialBlack,
        ),
      };
    }
    // A soft badge shows by its pale fill alone, with no outline.
    return switch (tone) {
      CatchBadgeTone.neutral => _neutral(t, CatchRootScope.groundOf(context)),
      CatchBadgeTone.success => _BadgePalette(t.tintMint, t.deepMint),
      CatchBadgeTone.warning => _BadgePalette(t.tintYellow, t.deepYellow),
      CatchBadgeTone.danger => _BadgePalette(t.tintCoral, t.deepCoral),
      CatchBadgeTone.info => _BadgePalette(t.tintIndigo, t.deepIndigo),
      CatchBadgeTone.social => _BadgePalette(t.tintPink, t.deepPink),
    };
  }

  /// A pale fill that differs from the ground under it: grey on a white
  /// ground, white inside a grey tile. On a format color it takes the white
  /// wash and the ink the system uses there, in both themes.
  static _BadgePalette _neutral(CatchTokens t, CatchGround ground) =>
      switch (ground) {
        CatchGround.ground ||
        CatchGround.nested ||
        CatchGround.night => _BadgePalette(t.tile, t.ink2),
        CatchGround.tile ||
        CatchGround.nightTile => _BadgePalette(t.nested, t.ink2),
        CatchGround.colour => _BadgePalette(
          CatchTokens.editorialWhite.withValues(
            alpha: GeneratedCatchOpacityTokens.onColour,
          ),
          t.onFormat,
        ),
      };
}
