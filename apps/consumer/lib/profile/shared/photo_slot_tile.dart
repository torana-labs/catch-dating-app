import 'package:catch_consumer_app/profile/shared/photo_grid_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class PhotoSlotTile extends StatelessWidget {
  const PhotoSlotTile({
    super.key,
    required this.index,
    required this.url,
    required this.isLoading,
    required this.isActive,
    required this.onTap,
    this.prompt,
    this.badgeLabel,
    this.onDelete,
    this.isReorderTarget = false,
  });

  final int index;
  final String? url;
  final bool isLoading;
  final bool isActive;
  final VoidCallback onTap;
  final PhotoPromptAnswer? prompt;
  final String? badgeLabel;
  final VoidCallback? onDelete;
  final bool isReorderTarget;

  @override
  Widget build(BuildContext context) {
    final label = switch ((url != null, isLoading, isActive)) {
      (true, true, _) =>
        context.l10n.imageUploadsPhotoSlotLabelPhotoValue1Uploading(
          value1: index + 1,
        ),
      (true, false, _) =>
        context.l10n.imageUploadsPhotoSlotLabelEditPhotoValue1(
          value1: index + 1,
        ),
      (false, true, _) =>
        context.l10n.imageUploadsPhotoSlotLabelPhotoValue1Uploading(
          value1: index + 1,
        ),
      (false, false, true) =>
        context.l10n.imageUploadsPhotoSlotLabelAddPhotoValue1(
          value1: index + 1,
        ),
      _ => context.l10n.imageUploadsPhotoSlotLabelPhotoSlotValue1Unavailable(
        value1: index + 1,
      ),
    };

    final prompt = url == null || isLoading ? null : this.prompt?.displayPrompt;
    return CatchPhotoGridTile(
      label: [label, ?prompt].join(' · '),
      photoUrl: url,
      loading: isLoading,
      onPress: isActive ? onTap : null,
      placeholderLabel: context.l10n.imageUploadsPhotoSlotTextPhotoPadleft(
        padLeft: (index + 1).toString().padLeft(2, '0'),
      ),
      badge: badgeLabel,
      onDelete: onDelete,
      deleteLabel: context.l10n.imageUploadsPhotoSlotMessageDeletePhotoValue1(
        value1: index + 1,
      ),
      deleteKey: PhotoGridKeys.delete(index),
      reorderTarget: isReorderTarget,
    );
  }
}
