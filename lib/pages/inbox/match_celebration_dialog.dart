import 'package:catch_dating_app/contexts/connections/domain/match.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/pages/celebration/celebration_effects_controller.dart';
import 'package:catch_dating_app/pages/celebration/celebration_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MatchCelebrationDialog extends ConsumerWidget {
  const MatchCelebrationDialog({
    super.key,
    required this.match,
    required this.otherUid,
    required this.onSendMessage,
    required this.onKeepSwiping,
  });

  final Match match;
  final String otherUid;
  final VoidCallback onSendMessage;
  final VoidCallback onKeepSwiping;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(watchPublicProfileProvider(otherUid));

    final profile = catchAsyncStateFromAsyncValue(profileAsync).value;
    final name = profile?.name ?? '…';
    final photoUrl = profile?.primaryPhotoThumbnailUrl;

    return CelebrationScreen(
      kind: CelebrationMomentKind.match,
      eyebrow: context.l10n.matchesMatchCelebrationDialogEyebrowNewCatch,
      title: context.l10n.matchesMatchCelebrationDialogTitleItSACatch,
      message: context.l10n.matchesMatchCelebrationDialogMessageYouAndNameBoth(
        name: name,
      ),
      icon: CatchIcons.like,
      visual: Align(
        alignment: AlignmentDirectional.centerStart,
        child: CatchAvatar.system(
          size: CatchAvatarSize.xxl,
          name: name,
          imageUrl: photoUrl,
        ),
      ),
      details: [
        CelebrationDetail(
          icon: CatchIcons.like,
          label: context.l10n.matchesMatchCelebrationDialogLabelMatch,
          value: context.l10n.matchesCelebrationLikedBack(name: name),
        ),
      ],
      note: context
          .l10n
          .matchesMatchCelebrationDialogNoteStartWithSomethingSpecific,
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
