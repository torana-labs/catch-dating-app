import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_metric_value.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

enum CatchMetricTileVariant { display, mono }

/// plain: no box. surface: the grey tile. tinted: a faint ink shade, for a
/// stat that sits on a format colour.
enum CatchMetricTileMode { plain, surface, tinted }

/// The colour of a [CatchMetricTile.stat] note.
enum CatchMetricTileTone { secondary, success, warning, danger }

/// One caller-formatted value and its label, with an optional icon or unit.
///
/// The compact recipe retains the metric rail's centered value/unit baseline
/// and bounded label behavior. Display values keep natural-height text. Data
/// completeness, status labels and explanatory captions have their own typed
/// contract in CatchDataQualityMetricTile.
///
/// [CatchMetricTile.stat] is the system Stat: a tile with the label as a
/// kicker, the value large, and a note under it, such as "Up 18%" in success.
/// A row of them is a `CatchStack` row with `equal` set.
class CatchMetricTile extends StatelessWidget {
  const CatchMetricTile({
    super.key,
    this.icon,
    this._value,
    required String this._label,
    this.highlight = false,
    this.center = false,
    this.variant = CatchMetricTileVariant.display,
    this.mode = CatchMetricTileMode.plain,
    this.padding,
    this.borderColor,
  }) : item = null,
       valueColor = null,
       unitColor = null,
       labelColor = null,
       expanded = false,
       note = null,
       noteTone = CatchMetricTileTone.secondary,
       _stat = false;

  /// The system Stat: a tile ([CatchMetricTileMode.surface], the default),
  /// or the system's inline layout ([CatchMetricTileMode.plain]): no box and
  /// a section-size value, for strips inside spotlights and sheets.
  /// [CatchMetricTileMode.tinted] is the tile in the ink of the colour it
  /// sits on, no taller than its text.
  const CatchMetricTile.stat({
    super.key,
    required String this._label,
    required String this._value,
    this.note,
    this.noteTone = CatchMetricTileTone.secondary,
    this.mode = CatchMetricTileMode.surface,
  }) : item = null,
       icon = null,
       highlight = false,
       center = false,
       variant = CatchMetricTileVariant.display,
       padding = null,
       borderColor = null,
       valueColor = null,
       unitColor = null,
       labelColor = null,
       expanded = false,
       _stat = true;

  const CatchMetricTile.compact({
    super.key,
    required CatchMetricValue this.item,
    this.valueColor,
    this.unitColor,
    this.labelColor,
    this.expanded = false,
  }) : _value = null,
       _label = null,
       icon = null,
       highlight = false,
       center = true,
       variant = CatchMetricTileVariant.mono,
       mode = CatchMetricTileMode.plain,
       padding = null,
       borderColor = null,
       note = null,
       noteTone = CatchMetricTileTone.secondary,
       _stat = false;

  final IconData? icon;
  final String? _value;
  final String? _label;
  final CatchMetricValue? item;
  final bool highlight;
  final bool center;
  final CatchMetricTileVariant variant;
  final CatchMetricTileMode mode;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final Color? valueColor;
  final Color? unitColor;
  final Color? labelColor;
  final bool expanded;

  /// The stat's note under the value.
  final String? note;
  final CatchMetricTileTone noteTone;
  final bool _stat;

  /// A stat tile's least height, so a row of them lines up.
  static const double statMinHeight = 118;

  String? get value => item?.value ?? _value;
  String get label => item?.label ?? _label!;

  @override
  Widget build(BuildContext context) {
    if (_stat) {
      final note = this.note;
      final inline = mode == CatchMetricTileMode.plain;
      final tinted = mode == CatchMetricTileMode.tinted;
      final stat = Column(
        // Beside a stat whose label takes two lines, the values still line up.
        mainAxisAlignment: tinted
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CatchSpacing.micro6,
        children: [
          // A tile reads its label first; the inline layout puts the number
          // over its label, in the ink of what it sits on, as the system
          // Stat does in spotlights, posters and strips.
          if (!inline)
            CatchText(
              label,
              variant: CatchTextVariant.labelKicker,
              tone: tinted ? CatchTextTone.inherit : CatchTextTone.secondary,
            ),
          // A tinted stat is often a third of a card: a long number shrinks
          // to its box instead of losing digits.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: CatchText(
              value!,
              variant: inline
                  ? CatchTextVariant.displaySection
                  : CatchTextVariant.displayTitle,
              numeric: true,
              maxLines: 1,
            ),
          ),
          if (inline) CatchText(label, variant: CatchTextVariant.labelKicker),
          if (note != null)
            CatchText(
              note,
              variant: CatchTextVariant.labelKicker,
              tone: switch (noteTone) {
                CatchMetricTileTone.secondary => CatchTextTone.secondary,
                CatchMetricTileTone.success => CatchTextTone.success,
                CatchMetricTileTone.warning => CatchTextTone.warning,
                CatchMetricTileTone.danger => CatchTextTone.danger,
              },
            ),
        ],
      );
      if (inline) return stat;
      if (tinted) {
        return CatchPaintSurface(
          backgroundColor: CatchTokens.of(
            context,
          ).ink.withValues(alpha: CatchOpacity.statOnColourFill),
          radius: CatchRadius.md,
          padding: const EdgeInsets.all(CatchSpacing.micro10),
          child: stat,
        );
      }
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: statMinHeight),
        child: CatchSurface(child: stat),
      );
    }
    final t = CatchTokens.of(context);
    // The quiet register sets a display value in the title role, 28 in the
    // platform font, as `@catch/web-ui` sets CatchMetricSection values.
    final quiet = CatchRootScope.registerOf(context) == CatchRegister.quiet;
    final compact = item;
    final reflow = MediaQuery.textScalerOf(context).scale(1) >= 1.4;
    final displayValue = value;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, color: t.primary, size: CatchIconSize.md),
          gapH6,
        ],
        if (compact != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  compact.value,
                  style: CatchTextStyles.mono(context, color: valueColor),
                ),
                if (compact.unit.isNotEmpty) ...[
                  gapW2,
                  Text(
                    compact.unit,
                    style: CatchTextStyles.mono(
                      context,
                      color: unitColor ?? t.ink2,
                    ),
                  ),
                ],
              ],
            ),
          )
        else if (displayValue != null)
          Text(
            displayValue,
            style: variant == CatchMetricTileVariant.mono
                ? CatchTextStyles.mono(
                    context,
                    color: highlight ? t.primary : t.ink,
                  )
                : quiet
                ? CatchTextVariant.displayTitle
                      .style(
                        CatchWindowSize.compact,
                        register: CatchRegister.quiet,
                      )
                      .copyWith(color: highlight ? t.primary : t.ink)
                : CatchTextStyles.metric(
                    context,
                    color: highlight ? t.primary : t.ink,
                  ),
            textAlign: center ? TextAlign.center : null,
          ),
        if (compact != null) gapH2 else gapH4,
        Text(
          label,
          style: CatchTextStyles.supporting(
            context,
            color: compact != null
                ? labelColor ?? t.ink3
                : highlight
                ? t.primary
                : t.ink2,
          ),
          textAlign: center ? TextAlign.center : null,
          maxLines: compact == null
              ? null
              : reflow
              ? 2
              : 1,
          overflow: compact == null
              ? null
              : reflow
              ? TextOverflow.visible
              : TextOverflow.ellipsis,
        ),
      ],
    );
    final tile = mode == CatchMetricTileMode.surface
        ? CatchPaintSurface(
            padding: padding ?? CatchInsets.contentDense,
            borderRole: borderColor == null ? CatchBorderRole.boundary : null,
            borderSpec: borderColor == null
                ? null
                : CatchBorder.resolve(
                    t,
                    CatchBorderRole.boundary,
                    color: borderColor,
                  ),
            child: content,
          )
        : content;
    return expanded ? Expanded(child: tile) : tile;
  }
}
