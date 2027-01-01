import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_metric_section.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_disclosure_icon.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The colour of a [CatchMetricTile.stat] note.
enum CatchMetricTileTone { secondary, success, warning, danger }

/// The system Stat: the label, the value large, and a note under it, such as
/// "Up 18%" in success. Several go in a `CatchMetricSection`.
///
/// A number always sits in a box. On the page that is a grey tile; inside a
/// tile, a card in a colour or a sheet it is an inner box in a faint shade of
/// the ink around it. The tile sees where it is, so a screen never says.
class CatchMetricTile extends StatelessWidget {
  const CatchMetricTile.stat({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.noteTone = CatchMetricTileTone.secondary,
    this.onPress,
  });

  final String label;
  final String value;

  /// The line under the value.
  final String? note;
  final CatchMetricTileTone noteTone;

  /// Opens what the number is about: the whole tile is then a button, with a
  /// mark beside its label.
  final VoidCallback? onPress;

  /// A stat tile's least height, so a row of them lines up. In the Host app a
  /// [CatchMetricSection] does that itself, and its tiles are no taller than
  /// what they hold.
  static const double statMinHeight = 118;

  /// Whether a tile here is an inner box: it sits in something that has a fill
  /// of its own.
  static bool isInner(BuildContext context) =>
      switch (CatchRootScope.groundOf(context)) {
        CatchGround.ground => false,
        // A dark page and an ink card are the same ground.
        CatchGround.night =>
          context.findAncestorWidgetOfExactType<CatchSurface>()?.block ==
              CatchSurfaceBlock.spotlight,
        CatchGround.tile ||
        CatchGround.nested ||
        CatchGround.colour ||
        CatchGround.nightTile ||
        CatchGround.nightNested => true,
      };

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    final inner = onPress == null && isInner(context);
    final stat = Column(
      // Beside a stat whose label takes two lines, the values still line up.
      mainAxisAlignment: inner
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: CatchSpacing.micro6,
      children: [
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
              const CatchDisclosureIcon(),
            ],
          )
        else
          CatchText(
            label,
            variant: CatchTextVariant.labelKicker,
            tone: inner ? CatchTextTone.inherit : CatchTextTone.secondary,
          ),
        // An inner box is often a third of a card: a long number shrinks
        // to its box instead of losing digits.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: CatchText(
            value,
            variant: CatchTextVariant.displayTitle,
            numeric: true,
            maxLines: 1,
          ),
        ),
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
    if (inner) {
      return CatchPaintSurface(
        backgroundColor: CatchTokens.of(
          context,
        ).ink.withValues(alpha: CatchOpacity.statOnColourFill),
        radius: CatchRadius.md,
        padding: const EdgeInsets.all(CatchSpacing.micro10),
        child: stat,
      );
    }
    final fits =
        CatchRootScope.registerOf(context) == CatchRegister.quiet &&
        context.findAncestorWidgetOfExactType<CatchMetricSection>() != null;
    final minHeight = fits ? 0.0 : statMinHeight;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      // A press layer centers what it holds, so the stat fills its tile and
      // starts at the top, level with the tile beside it.
      child: CatchSurface(
        onPress: onPress,
        child: onPress == null
            ? stat
            : ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0,
                    minHeight - CatchSurfacePadding.md.extent * 2,
                  ),
                ),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: stat,
                ),
              ),
      ),
    );
  }
}
