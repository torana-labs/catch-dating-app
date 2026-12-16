part of '../organizer_list_tile.dart';

const double _avatarChipTileSize = CatchSpacing.s16;
const double _avatarChipColumnWidth =
    CatchLayout.organizerAvatarRailColumnWidth;

class AvatarChip extends StatelessWidget {
  const AvatarChip({
    super.key,
    required this.organizer,
    this.showLiveBadge = false,
    this.onTap,
  });

  final Organizer organizer;
  final bool showLiveBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final ring = CatchBorder.resolve(
      t,
      showLiveBadge ? CatchBorderRole.selected : CatchBorderRole.boundary,
    );
    final ringInset = CatchInsets.iconChipContentTight;

    return Semantics(
      button: onTap != null,
      label: context.l10n.organizersAvatarChipLabelOpenNameOrganizer(
        name: organizer.name,
      ),
      child: CatchSurface(
        block: CatchSurfaceBlock.plain,
        onPress: onTap,
        child: SizedBox(
          width: _avatarChipColumnWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
              DecoratedBox(
                // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                decoration: BoxDecoration(
                  color: t.surface,
                  shape: BoxShape.circle,
                  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                  border: Border.all(color: ring.color, width: ring.width),
                ),
                child: Padding(
                  padding: ringInset,
                  child: CatchAvatarViewport(
                    size: _avatarChipTileSize - ringInset.horizontal,
                    child: OrganizerImage(
                      organizer: organizer,
                      preferProfileImage: true,
                    ),
                  ),
                ),
              ),
              gapH6,
              CatchText(
                organizer.name,
                variant: CatchTextVariant.labelBadge,
                tone: CatchTextTone.primary,
                align: TextAlign.center,
                maxLines: 1,
              ),
              if (showLiveBadge) ...[
                gapH2,
                CatchText(
                  context.l10n.organizersAvatarChipTextEventSoon,
                  variant: CatchTextVariant.labelBadge,
                  tone: CatchTextTone.primary,
                  align: TextAlign.center,
                  maxLines: 1,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
