import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_photo_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Photos (RbProgPhotos): a chip per function's album over the photos it
/// shows, and who can see them. Add photos is the page's dock.
class HostProgramPhotosBody extends StatelessWidget {
  const HostProgramPhotosBody({
    super.key,
    required this.status,
    required this.albums,
    required this.functionId,
    required this.photos,
    required this.onAlbum,
    required this.onRetry,
  });

  final HostProgramStatus status;

  /// Every album, empty until they are read. They stay while one album loads.
  final List<ProgramPhotoAlbum> albums;

  /// The open album; null shows every photo.
  final String? functionId;
  final List<ProgramPhoto> photos;
  final ValueChanged<String?> onAlbum;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final perLine =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact ? 3 : 6;
    return CatchDataBody<List<ProgramPhoto>>(
      data: switch (status) {
        HostProgramStatus.loading => const CatchData.loading(),
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready => CatchData.ready(photos),
      },
      sample: _sample,
      header: albums.isEmpty
          ? null
          : CatchRail(
              label: l10n.hostProgramPhotosTitle,
              children: [
                for (final (id, name, count) in [
                  (
                    null,
                    l10n.hostProgramPhotosAll,
                    albums.fold(0, (sum, album) => sum + album.photoCount),
                  ),
                  for (final album in albums)
                    if (album.functionId case final id?)
                      (id, album.name ?? '', album.photoCount),
                ])
                  CatchChip.selectable(
                    key: ValueKey<String>('host-photo-album-${id ?? 'all'}'),
                    label: name,
                    count: count,
                    selected: id == functionId,
                    contractExemption:
                        'A filter of these photos; nothing is stored.',
                    onChanged: (_) => onAlbum(id),
                  ),
              ],
            ),
      sectionsBuilder: (photos) => [
        CatchSection(
          dividers: CatchSectionPlacement.spaced,
          empty: l10n.hostProgramPhotosEmpty,
          children: [
            for (var first = 0; first < photos.length; first += perLine)
              CatchStack.gridLine(
                children: [
                  for (var index = first; index < first + perLine; index++)
                    if (photos.elementAtOrNull(index) case final photo?)
                      CatchNetworkImage(
                        photo.url ?? '',
                        key: ValueKey<String>('host-photo-${photo.photoId}'),
                        aspect: 1,
                        corner: CatchNetworkImageSize.md,
                        placeholder: CatchNetworkImageColor.tile,
                        semanticLabel:
                            photo.caption ?? l10n.hostProgramPhotosPhoto,
                      )
                    else
                      const SizedBox.shrink(),
                ],
              ),
          ],
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.protected,
          body: l10n.hostProgramPhotosPrivacy,
        ),
      ],
    );
  }
}

final _sample = [
  for (var photo = 0; photo < 6; photo++)
    ProgramPhoto(
      photoId: '$photo',
      functionId: null,
      caption: null,
      status: ProgramPhotoStatus.visible,
      url: null,
      revision: 0,
    ),
];
