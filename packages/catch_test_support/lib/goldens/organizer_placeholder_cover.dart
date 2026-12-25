import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A quiet drawn cover, seeded by the organizer. The entity material golden and
/// the gallery's poster cases draw it; the apps show the real covers.
class OrganizerPlaceholderCover extends StatelessWidget {
  const OrganizerPlaceholderCover({
    super.key,
    required this.organizer,
    this.compact = false,
  });

  final Organizer organizer;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = OrganizerCoverVisualPalette.forOrganizer(
      context,
      organizer,
    );

    return CatchPatternCover(
      colors: CatchPatternCoverColors(
        start: palette.start,
        end: palette.end,
        line: palette.line,
        block: palette.block,
        accent: palette.accent,
      ),
      child: CatchIconTile(
        icon: CatchIcons.location,
        iconColor: palette.icon,
        backgroundColor: palette.iconFill,
        borderColor: palette.iconBorder,
        size: compact ? 42 : 62,
        iconSize: compact ? 23 : 32,
        radius: compact ? 16 : 22,
      ),
    );
  }
}

class OrganizerCoverVisualPalette {
  const OrganizerCoverVisualPalette({
    required this.start,
    required this.end,
    required this.line,
    required this.block,
    required this.accent,
    required this.iconFill,
    required this.iconBorder,
    required this.icon,
    required this.text,
  });

  final Color start;
  final Color end;
  final Color line;
  final Color block;
  final Color accent;
  final Color iconFill;
  final Color iconBorder;
  final Color icon;
  final Color text;

  static OrganizerCoverVisualPalette forOrganizer(
    BuildContext context,
    Organizer organizer,
  ) => forSeed('${organizer.id}:${organizer.name}', context: context);

  static OrganizerCoverVisualPalette forSeed(
    String seed, {
    BuildContext? context,
  }) {
    final t = context != null
        ? CatchTokens.of(context)
        : CatchTokens.editorialLight;
    final palette = context != null
        ? ActivityPalette.of(context)
        : ActivityPalette.light;

    final kinds = ActivityKind.values;
    final i1 = seed.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    final i2 = (i1 * 7) % kinds.length;
    final swatch = palette.forKind(kinds[i1 % kinds.length]);
    final mixer = palette.forKind(kinds[i2]);

    final accent = Color.alphaBlend(
      mixer.accent.withValues(alpha: CatchOpacity.organizerCoverAccentBlend),
      swatch.accent,
    );
    final deep = Color.alphaBlend(
      mixer.deep.withValues(alpha: CatchOpacity.organizerCoverDeepBlend),
      swatch.deep,
    );

    return OrganizerCoverVisualPalette(
      start: Color.alphaBlend(
        accent.withValues(alpha: CatchOpacity.organizerCoverHighlightOverlay),
        t.surface,
      ),
      end: Color.alphaBlend(
        deep.withValues(alpha: CatchOpacity.controlOverlayPressed),
        t.surface,
      ),
      line: accent.withValues(alpha: CatchOpacity.organizerCoverPaletteLine),
      block: accent.withValues(alpha: CatchOpacity.organizerCoverPaletteBlock),
      accent: accent,
      iconFill: t.surface.withValues(
        alpha: CatchOpacity.organizerCoverChipFill,
      ),
      iconBorder: accent.withValues(
        alpha: CatchOpacity.organizerCoverPatternLine,
      ),
      icon: accent,
      text: t.ink2,
    );
  }
}
