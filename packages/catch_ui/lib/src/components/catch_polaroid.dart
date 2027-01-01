import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical person material: a portrait-first instant photograph with a
/// quiet handwritten-note lane rendered in Catch's editorial typography.
///
/// Product context remains outside the object. Event overlap, reactions, and
/// relationship state may be supplied as overlays or surrounding composition,
/// but the polaroid itself only represents the person.
class CatchPolaroid extends StatelessWidget {
  const CatchPolaroid({
    super.key,
    required this.media,
    required this.name,
    this.kicker,
    this.meta,
    this.mediaOverlay,
    this.accentColor,
    this.onTap,
    this.showArrow = false,
  });

  final Widget media;
  final String name;
  final String? kicker;
  final String? meta;
  final Widget? mediaOverlay;
  final Color? accentColor;
  final VoidCallback? onTap;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final kickerText = kicker?.trim();
    final metaText = meta?.trim();
    final overlay = mediaOverlay;
    final body = CatchStack(
      gap: CatchStackGap.g12,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(CatchRadius.lg),
          child: AspectRatio(
            aspectRatio: CatchAspectRatio.portrait4x5,
            child: Stack(fit: StackFit.expand, children: [media, ?overlay]),
          ),
        ),
        CatchStack(
          gap: CatchStackGap.g4,
          children: [
            if (kickerText != null && kickerText.isNotEmpty)
              CatchText(kickerText, variant: CatchTextVariant.labelKicker),
            Row(
              children: [
                Expanded(
                  child: CatchText(
                    name,
                    variant: CatchTextVariant.displaySection,
                  ),
                ),
                if (showArrow) CatchIcon(CatchIcons.disclosure),
              ],
            ),
            if (metaText != null && metaText.isNotEmpty)
              CatchText(
                metaText,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
      ],
    );
    final tap = onTap;
    return tap == null
        ? body
        : CatchSurface(
            block: CatchSurfaceBlock.plain,
            onPress: tap,
            child: body,
          );
  }
}
