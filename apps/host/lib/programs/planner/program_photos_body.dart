import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_photo_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

const _albumColors = [
  CatchSurfaceColor.nightsOut,
  CatchSurfaceColor.dinner,
  CatchSurfaceColor.courts,
  CatchSurfaceColor.games,
  CatchSurfaceColor.run,
];

/// Photos (RbProgPhotos): the page title, one coloured tile per function
/// album two to a row, the open album's photos with Add photos, where
/// photos come from and the privacy note.
class HostProgramPhotosBody extends StatelessWidget {
  const HostProgramPhotosBody({
    super.key,
    required this.status,
    required this.photos,
    required this.now,
    required this.onAlbum,
    required this.onAdd,
    required this.onRetry,
    this.functionId,
    this.albums,
    this.error,
    this.onAddFunction,
    this.uploading = false,
  });

  final HostProgramStatus status;

  /// Why the photos could not be read.
  final Object? error;

  /// The open album's photos, null until they are read.
  final ProgramPhotos? photos;

  /// The function whose album is open; null for every photo.
  final String? functionId;

  /// The albums from the last read. Another album is another read, and the
  /// tiles stay while it is on its way.
  final List<ProgramPhotoAlbum>? albums;

  /// Adds the first function; null when the program takes no changes.
  final VoidCallback? onAddFunction;
  final DateTime now;

  /// Opens a function's album; null shows every photo.
  final ValueChanged<String?> onAlbum;

  /// Adds a photo from this phone to the open album.
  final VoidCallback onAdd;
  final VoidCallback onRetry;
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photos = this.photos;
    final albums = photos?.albums ?? this.albums;
    if (albums == null) {
      return HostProgramStateBody(
        status: status,
        title: l10n.loadFailedPhotos,
        error: error,
        shape: CatchSkeletonBlock.photos,
        onRetry: onRetry,
      );
    }
    if (albums.isEmpty) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(switch (onAddFunction) {
          null => CatchEmptyReason.fillsItself(
            title: l10n.hostProgramPhotosNone,
          ),
          final add => CatchEmptyReason.needsFirst(
            title: l10n.emptyPhotosNoFunctionsYetTitle,
            message: l10n.emptyPhotosNoFunctionsYetBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-photos-add-function'),
              label: l10n.hostProgramAddFunction,
              onPressed: add,
            ),
          ),
        }, icon: CatchIcons.photos),
      );
    }
    final open = albums
        .where(
          (album) => album.functionId != null && album.functionId == functionId,
        )
        .firstOrNull;
    final ready = status == HostProgramStatus.ready && photos != null;
    // The album's photos, three to a line.
    final lines = CatchFilled.of([
      if (ready)
        for (var index = 0; index < photos.photos.length; index += 3)
          photos.photos.skip(index).take(3).toList(),
    ]);
    final tiles = [
      for (var index = 0; index < albums.length; index++)
        _HostProgramAlbumTile(
          album: albums[index],
          color: _albumColors[index % 5],
          now: now,
          onAlbum: onAlbum,
        ),
    ];
    return CatchPageBody.screen(
      body: status == HostProgramStatus.error
          ? CatchLocalizedErrorState(
              error ?? status,
              title: l10n.loadFailedPhotos,
              onRetry: onRetry,
            )
          : ready && lines == null
          ? CatchEmptyState.because(
              CatchEmptyReason.firstUse(
                title: l10n.hostProgramPhotosNone,
                action: CatchEmptyAction(
                  key: const ValueKey<String>('host-photos-first'),
                  label: l10n.hostProgramPhotosAdd,
                  onPressed: () {
                    if (!uploading) onAdd();
                  },
                ),
              ),
              icon: CatchIcons.photo,
            )
          : null,
      children: [
        CatchText(
          l10n.hostProgramPhotosTitle,
          variant: CatchTextVariant.pageTitle,
        ),
        for (var index = 0; index < tiles.length; index += 2)
          CatchStack.gridLine(
            children: [
              tiles[index],
              if (index + 1 < tiles.length)
                tiles[index + 1]
              else
                const CatchStack(children: []),
            ],
          ),
        if (lines == null)
          CatchText(
            open?.name ?? l10n.hostProgramPhotosAll,
            variant: CatchTextVariant.sectionTitle,
          ),
        if (status == HostProgramStatus.loading)
          const CatchSkeleton.page(CatchSkeletonBlock.photos),
        if (lines != null) ...[
          CatchSection(
            title: open?.name ?? l10n.hostProgramPhotosAll,
            action: CatchSectionAction(
              label: l10n.hostProgramPhotosAdd,
              onPressed: uploading ? null : onAdd,
            ),
            dividers: CatchSectionPlacement.none,
            children: [
              for (final line in lines)
                CatchStack.gridLine(
                  gap: CatchStackGap.g8,
                  children: [
                    for (final photo in line)
                      CatchNetworkImage(
                        photo.url ?? '',
                        key: ValueKey<String>('host-photo-${photo.photoId}'),
                        aspect: 1,
                        corner: CatchNetworkImageSize.md,
                        placeholder: CatchNetworkImageColor.tile,
                        semanticLabel:
                            photo.caption ?? l10n.hostProgramPhotosPhoto,
                      ),
                    for (var pad = line.length; pad < 3; pad++)
                      const CatchStack(children: []),
                  ],
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramPhotosSources,
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('host-photos-from-phone'),
                icon: CatchIcons.addPhoto,
                title: l10n.hostProgramPhotosFromPhone,
                subtitle: open == null
                    ? l10n.hostProgramPhotosFromPhoneAll
                    : l10n.hostProgramPhotosFromPhoneAlbum(name: open.name!),
                end: CatchRowEnd.action(
                  label: l10n.hostProgramPhotosAddShort,
                  onPressed: uploading ? null : onAdd,
                ),
                onTap: null,
              ),
            ],
          ),
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.protected,
            body: l10n.hostProgramPhotosPrivacy,
          ),
        ],
      ],
    );
  }
}

/// One album: a coloured square with its name and photo count, or when it
/// starts if it has no photos yet.
class _HostProgramAlbumTile extends StatelessWidget {
  const _HostProgramAlbumTile({
    required this.album,
    required this.color,
    required this.now,
    required this.onAlbum,
  });

  final ProgramPhotoAlbum album;
  final CatchSurfaceColor color;
  final DateTime now;
  final ValueChanged<String?> onAlbum;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final startsAt = album.startsAt;
    final note = album.photoCount > 0
        ? l10n.hostProgramPhotosCount(count: album.photoCount)
        : startsAt != null && startsAt.isAfter(now)
        ? AppTimeFormatters.weekdayDayMonth(startsAt)
        : l10n.hostProgramPhotosNone;
    final name = album.name ?? l10n.hostProgramPhotosOther;
    return CatchSurface(
      key: ValueKey<String>('host-photo-album-${album.functionId ?? 'other'}'),
      block: CatchSurfaceBlock.spotlight,
      color: color,
      aspect: 1,
      semanticLabel: '$name, $note',
      onPress: () => onAlbum(album.functionId),
      child: CatchStack(
        justify: CatchStackJustify.end,
        gap: CatchStackGap.g4,
        children: [
          CatchText(name, variant: CatchTextVariant.displaySm),
          CatchText(note, variant: CatchTextVariant.bodySmall),
        ],
      ),
    );
  }
}
