import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_pages/celebration/celebration_screen.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MatchCelebrationDialog extends ConsumerWidget {
  const MatchCelebrationDialog({
    super.key,
    required this.otherUid,
    required this.onSendMessage,
    required this.onKeepSwiping,
  });

  final String otherUid;
  final VoidCallback onSendMessage;
  final VoidCallback onKeepSwiping;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(watchPublicProfileProvider(otherUid));

    final profile = catchAsyncStateFromAsyncValue(profileAsync).value;
    final name = profile?.name ?? '…';
    final viewer = catchAsyncStateFromAsyncValue(
      ref.watch(watchUserProfileProvider),
    ).value;
    final photoUrl = profile?.primaryPhotoThumbnailUrl;

    return CelebrationScreen(
      kind: CelebrationMomentKind.match,
      title: context.l10n.matchesMatchCelebrationDialogTitleItSACatch,
      message: context.l10n.matchesMatchCelebrationDialogMessageYouAndNameBoth(
        name: name,
      ),
      icon: CatchIcons.like,
      // Both faces, because it took both of them.
      visual: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        children: [
          if (viewer != null)
            CatchAvatar.system(
              size: CatchAvatarSize.xxl,
              name: viewer.name,
              imageUrl: viewer.primaryPhotoThumbnailUrl,
            ),
          CatchAvatar.system(
            size: CatchAvatarSize.xxl,
            name: name,
            imageUrl: photoUrl,
          ),
        ],
      ),
      primaryAction: CelebrationAction(
        label: context.l10n.matchesMatchCelebrationDialogLabelSendAMessage,
        onPressed: onSendMessage,
      ),
      secondaryAction: CelebrationAction(
        label: context.l10n.matchesMatchCelebrationDialogLabelKeepCatching,
        onPressed: onKeepSwiping,
      ),
      onClose: onKeepSwiping,
    );
  }
}
