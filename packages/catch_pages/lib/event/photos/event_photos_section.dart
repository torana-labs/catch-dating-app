import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photos_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event's photos for the people who came and for its host team: the
/// photos in a strip (tap one to open it), a box with one row per photo still
/// uploading, and Add photos while this person can add one.
///
/// It binds [EventPhotosState] to library components and draws nothing
/// itself; the owner picks, uploads and opens photos.
class EventPhotosSection extends StatelessWidget {
  const EventPhotosSection({
    super.key,
    required this.state,
    required this.onAdd,
    required this.onOpen,
    required this.onRetry,
    required this.onDismiss,
    this.online = true,
    this.extra = const [],
    this.error,
  });

  /// Null while the album loads.
  final EventPhotosState? state;
  final VoidCallback onAdd;
  final ValueChanged<EventHostPhoto> onOpen;
  final ValueChanged<String> onRetry;
  final ValueChanged<String> onDismiss;
  final bool online;

  /// Rows after the photos, such as telling guests they are ready.
  final List<Widget> extra;

  /// Why no photo could be picked, under Add photos.
  final Object? error;

  static const double thumbnailWidth = 120;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = this.state;
    if (state == null) {
      return CatchSection(
        key: const ValueKey<String>('event-photos'),
        title: l10n.eventPhotosTitle,
        dividers: CatchSectionPlacement.none,
        children: [
          CatchSkeleton.content(
            child: CatchRail(
              label: '',
              itemWidth: thumbnailWidth,
              children: [
                for (var index = 0; index < 3; index++)
                  const CatchNetworkImage(
                    '',
                    aspect: 1,
                    corner: CatchNetworkImageSize.md,
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final album = state.album;
    final host = album.canManage;
    final photos = state.photos;
    final title = host
        ? l10n.eventPhotosHostTitle
        : album.guestPhotos
        ? l10n.eventPhotosTitle
        : l10n.eventPhotosFromHostTitle;
    final strip = CatchSection(
      key: const ValueKey<String>('event-photos'),
      title: title,
      // The rail runs past the page's side, so it takes no box.
      dividers: CatchSectionPlacement.none,
      action: state.canAdd
          ? CatchSectionAction(
              label: l10n.eventPhotosAdd,
              onPressed: online ? onAdd : null,
            )
          : null,
      note: state.isFull
          ? l10n.eventPhotosCount(count: album.used, max: album.maxPhotos)
          : null,
      empty: state.uploads.isNotEmpty
          ? null
          : host
          ? l10n.eventPhotosHostEmpty
          : l10n.eventPhotosGuestEmpty,
      footer: !online && state.canAdd
          ? CatchText(
              l10n.eventPhotosOffline,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            )
          : photos.isNotEmpty || state.uploads.isNotEmpty
          ? CatchText(
              state.isFull
                  ? l10n.eventPhotosFull
                  : host
                  ? l10n.eventPhotosHostNote
                  : album.guestPhotos
                  ? l10n.eventPhotosGuestNote
                  : l10n.eventPhotosFromHostNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            )
          : null,
      children: [
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        if (state.waitingForHost > 0)
          CatchText(
            l10n.eventPhotosWaiting(count: state.waitingForHost),
            key: const ValueKey<String>('event-photos-waiting'),
          ),
        if (photos.isNotEmpty)
          // Neither the line above nor the captions' line may touch the photos.
          Padding(
            padding: CatchInsets.railBesideText,
            child: CatchRail(
              key: const ValueKey<String>('event-photos-rail'),
              label: title,
              itemWidth: thumbnailWidth,
              wrap: CatchRailMode.never,
              children: [
                for (final (index, photo) in photos.indexed)
                  EventPhotoTile(
                    key: ValueKey<String>('event-photo-${photo.photoId}'),
                    photo: photo,
                    caption: photo.held
                        ? host
                              ? l10n.eventPhotosHeldHost
                              : l10n.eventPhotosHeldGuest
                        : host && photo.fromGuest
                        ? l10n.eventPhotosFromGuest
                        : null,
                    semanticLabel: l10n.eventPhotosPhotoLabel(
                      index: index + 1,
                      count: photos.length,
                    ),
                    onOpen: () => onOpen(photo),
                  ),
              ],
            ),
          ),
      ],
    );
    final rows = [
      for (final upload in state.uploads)
        EventPhotoUploadRow(
          key: ValueKey<String>('event-photo-upload-${upload.photoId}'),
          upload: upload,
          onRetry: online ? () => onRetry(upload.photoId) : null,
          onDismiss: () => onDismiss(upload.photoId),
        ),
      ...extra,
    ];
    if (rows.isEmpty) return strip;
    return CatchStack(
      children: [
        strip,
        CatchSection(
          key: const ValueKey<String>('event-photos-rows'),
          children: rows,
        ),
      ],
    );
  }
}

/// One photo in the strip, with a word under it when it needs one.
class EventPhotoTile extends StatelessWidget {
  const EventPhotoTile({
    super.key,
    required this.photo,
    required this.caption,
    required this.semanticLabel,
    required this.onOpen,
  });

  final EventHostPhoto photo;
  final String? caption;
  final String semanticLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => CatchStack(
    gap: CatchStackGap.g4,
    children: [
      CatchSurface(
        padding: CatchSurfacePadding.none,
        semanticLabel: semanticLabel,
        onPress: onOpen,
        child: CatchNetworkImage(
          photo.thumbnailUrl,
          aspect: 1,
          corner: CatchNetworkImageSize.md,
          placeholder: CatchNetworkImageColor.tile,
        ),
      ),
      if (caption case final caption?)
        CatchText(
          caption,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
    ],
  );
}

/// One picked photo on its way, or why it didn't get there.
class EventPhotoUploadRow extends StatelessWidget {
  const EventPhotoUploadRow({
    super.key,
    required this.upload,
    required this.onRetry,
    required this.onDismiss,
  });

  final EventPhotoUpload upload;
  final VoidCallback? onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final percent = (upload.progress * 100).round();
    final title = switch (upload.stage) {
      EventPhotoUploadStage.preparing => l10n.eventPhotosPreparing,
      EventPhotoUploadStage.uploading => l10n.eventPhotosUploading(
        percent: percent,
      ),
      EventPhotoUploadStage.sharing => l10n.eventPhotosSharing,
      EventPhotoUploadStage.failed => l10n.eventPhotosFailed,
      EventPhotoUploadStage.refused => l10n.eventPhotosRefused,
    };
    return CatchIndexRow(
      icon: upload.isFailed ? CatchIcons.warning : CatchIcons.addPhoto,
      iconTone: upload.isFailed
          ? CatchIndexRowTone.danger
          : CatchIndexRowTone.neutral,
      title: title,
      titleMaxLines: 3,
      progress: upload.isFailed
          ? null
          : CatchIndexRowProgress(
              value: percent,
              label: l10n.eventPhotosUploadProgress,
            ),
      end: switch (upload.stage) {
        EventPhotoUploadStage.failed => CatchRowEnd.action(
          label: l10n.eventPhotosRetry,
          onPressed: onRetry,
        ),
        EventPhotoUploadStage.refused => CatchRowEnd.action(
          label: l10n.eventPhotosDismiss,
          onPressed: onDismiss,
        ),
        _ => const CatchRowEnd.none(),
      },
      onTap: upload.canRetry ? onDismiss : null,
      semanticLabel: upload.canRetry
          ? '$title. ${l10n.eventPhotosDismiss}'
          : null,
    );
  }
}
