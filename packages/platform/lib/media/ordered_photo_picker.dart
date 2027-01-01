import 'dart:typed_data';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

part 'ordered_photo_picker_models.dart';

class OrderedPhotoTile extends StatelessWidget {
  const OrderedPhotoTile({
    super.key,
    required this.photo,
    required this.index,
    required this.showCoverBadge,
    this.onRetry,
    this.onPress,
  });

  final OrderedPhotoPreview photo;
  final int index;
  final bool showCoverBadge;
  final VoidCallback? onRetry;

  /// Opens the photo's options: the whole tile is then one button.
  final VoidCallback? onPress;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final failed = photo.status == OrderedPhotoStatus.failed;
    final activelyUploading = photo.status == OrderedPhotoStatus.uploading;
    final percent = photo.progress == null
        ? null
        : (photo.progress!.clamp(0, 1) * 100).round();
    final statusLabel = failed
        ? photo.error == null
              ? context.l10n.coreOrderedPhotoPickerStatusUploadFailed
              : appErrorMessage(photo.error!, l10n: context.l10n)
        : photo.status == OrderedPhotoStatus.queued
        ? context.l10n.coreOrderedPhotoPickerStatusQueued
        : percent == null
        ? context.l10n.coreOrderedPhotoPickerStatusUploading
        : context.l10n.coreOrderedPhotoPickerStatusUploadingProgress(
            percent: percent,
          );
    final retryLabel = context.l10n.coreOrderedPhotoPickerActionRetry;

    final photoLabel = context.l10n.coreOrderedPhotoPickerLabelPhotoValue1(
      value1: index + 1,
    );
    final onPress = this.onPress;

    return Semantics(
      image: true,
      // A tile that opens options is a button that names the photo itself.
      label: onPress == null ? photoLabel : null,
      child: Tooltip(
        message: context.l10n.coreOrderedPhotoPickerMessagePhotoValue1(
          value1: index + 1,
        ),
        excludeFromSemantics: true,
        child: CatchMediaTile(
          onPress: onPress,
          semanticLabel: onPress == null
              ? null
              : '$photoLabel. '
                    '${context.l10n.coreOrderedPhotoPickerActionPhotoOptions}',
          children: [
            if (photo.bytes != null)
              CatchNetworkImage.memory(MemoryImage(photo.bytes!))
            else
              CatchNetworkImage(
                photo.imageUrl!,
                errorBuilder: (_, _, _) => CatchImageFallbackSurface(
                  backgroundColor: t.tile,
                  icon: CatchIcons.imageError,
                  iconColor: t.ink2,
                  iconSize: CatchIconSize.tile,
                ),
              ),
            if (showCoverBadge)
              Positioned(
                top: CatchSpacing.s1,
                left: CatchSpacing.s1,
                child: CatchBadge(
                  label: context.l10n.coreOrderedPhotoPickerTextCover,
                  emphasis: CatchBadgeEmphasis.solid,
                ),
              ),
            if (photo.status != OrderedPhotoStatus.ready)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: CatchMediaStatusBanner(
                  label: failed && onRetry != null
                      ? '$statusLabel · $retryLabel'
                      : statusLabel,
                  semanticLabel: failed && onRetry != null
                      ? '$statusLabel. $retryLabel'
                      : statusLabel,
                  busy: activelyUploading,
                  failed: failed,
                  onPress: failed ? onRetry : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
