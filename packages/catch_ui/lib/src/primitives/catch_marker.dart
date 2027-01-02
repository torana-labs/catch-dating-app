import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:material_ui/material_ui.dart';

/// dot: a status or a format. ring: a step not reached. check: a step done.
/// `@catch/web-ui` names the same as `kind`, and a number besides.
enum CatchMarkerVariant { dot, ring, check }

/// A dot's or ring's diameter: 8, 10 or 12. A check is 20.
enum CatchMarkerSize {
  sm(CatchSpacing.s2),
  md(CatchSpacing.micro10),
  lg(CatchSpacing.s3);

  const CatchMarkerSize(this.extent);

  final double extent;
}

/// The marker's colour. [format] takes the marker's own format, then the
/// nearest root's, then run.
enum CatchMarkerTone { ink, muted, success, warning, danger, format }

/// Dots, rings and checks: status lights, plan steps, legend keys.
///
/// The system Marker. It is decorative: the row or legend beside it carries
/// the meaning, so it excludes itself from semantics.
class CatchMarker extends StatelessWidget with CatchRowLead {
  const CatchMarker({
    super.key,
    this.variant = CatchMarkerVariant.dot,
    this.size = CatchMarkerSize.md,
    this.tone = CatchMarkerTone.ink,
    this.format,
  });

  final CatchMarkerVariant variant;
  final CatchMarkerSize size;
  final CatchMarkerTone tone;
  final CatchFormat? format;

  /// The extent of a check.
  static const double badgeExtent = CatchSpacing.s5;

  /// The colour [tone] paints on [ground], for legends that draw a key
  /// without a marker.
  static Color colorOf(
    BuildContext context, {
    required CatchMarkerTone tone,
    CatchFormat? format,
  }) {
    final t = CatchTokens.of(context);
    return switch (tone) {
      CatchMarkerTone.ink => t.ink,
      CatchMarkerTone.muted => t.ink3,
      CatchMarkerTone.success => t.formatCourts,
      CatchMarkerTone.warning => t.formatGames,
      CatchMarkerTone.danger => t.formatRun,
      CatchMarkerTone.format =>
        (format ?? CatchRootScope.maybeOf(context)?.format ?? CatchFormat.run)
            .accent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = colorOf(context, tone: tone, format: format);
    final extent = variant == CatchMarkerVariant.check
        ? badgeExtent
        : size.extent;
    final onMarker =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? CatchTokens.editorialWhite
        : CatchTokens.editorialBlack;
    final Widget? glyph = switch (variant) {
      CatchMarkerVariant.check => Icon(
        CatchIcons.check,
        size: CatchIconSize.xs,
        color: onMarker,
      ),
      _ => null,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: extent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: variant == CatchMarkerVariant.ring ? null : color,
            border: variant == CatchMarkerVariant.ring
                ? Border.all(color: color, width: CatchStroke.focusRing)
                : null,
          ),
          child: glyph == null ? null : Center(child: glyph),
        ),
      ),
    );
  }
}
