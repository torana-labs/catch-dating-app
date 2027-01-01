import 'package:catch_l10n/l10n.dart';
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
    this.badgeLabel,
    this.isReorderTarget = false,
  });

  final int index;
  final String? url;
  final bool isLoading;
  final bool isActive;
  final VoidCallback onTap;
  final String? badgeLabel;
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

    return CatchPhotoGridTile(
      label: label,
      photoUrl: url,
      loading: isLoading,
      onPress: isActive ? onTap : null,
      placeholderLabel: context.l10n.imageUploadsPhotoSlotTextPhotoPadleft(
        padLeft: (index + 1).toString().padLeft(2, '0'),
      ),
      badge: badgeLabel,
      reorderTarget: isReorderTarget,
    );
  }
}
