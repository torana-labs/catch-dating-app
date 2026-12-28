import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// plain: no box. surface: the grey tile. tinted: a faint ink shade, for a
/// stat that sits on a format colour.
enum CatchMetricTileMode { plain, surface, tinted }

/// The colour of a [CatchMetricTile.stat] note.
enum CatchMetricTileTone { secondary, success, warning, danger }

/// The system Stat: a tile with the label as a kicker, the value large, and a
/// note under it, such as "Up 18%" in success. A row of them is a `CatchStack`
/// row with `equal` set.
class CatchMetricTile extends StatelessWidget {
  /// A tile ([CatchMetricTileMode.surface], the default), or the system's
  /// inline layout ([CatchMetricTileMode.plain]): no box and a section-size
  /// value, for strips inside spotlights and sheets.
  /// [CatchMetricTileMode.tinted] is the tile in the ink of the colour it
  /// sits on, no taller than its text.
  const CatchMetricTile.stat({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.noteTone = CatchMetricTileTone.secondary,
    this.mode = CatchMetricTileMode.surface,
    this.onPress,
  }) : assert(onPress == null || mode == CatchMetricTileMode.surface);

  final String label;
  final String value;

  /// The line under the value.
  final String? note;
  final CatchMetricTileTone noteTone;
  final CatchMetricTileMode mode;

  /// Opens what the number is about: the whole tile is then a button, with a
  /// mark beside its label. Only a tile with its own surface takes a press.
  final VoidCallback? onPress;

  /// A stat tile's least height, so a row of them lines up.
  static const double statMinHeight = 118;

  @override
  Widget build(BuildContext context) {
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
        if (onPress != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchSpacing.s1,
            children: [
              Expanded(
                child: CatchText(
                  label,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                ),
              ),
              IconTheme.merge(
                data: IconThemeData(color: CatchTokens.of(context).ink3),
                child: CatchIcon(CatchIcons.disclosure, size: CatchIconSize.xs),
              ),
            ],
          )
        else if (!inline)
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
            value,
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
      child: CatchSurface(onPress: onPress, child: stat),
    );
  }
}
