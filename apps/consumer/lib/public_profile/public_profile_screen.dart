import 'package:catch_consumer_app/catches/shared/profile_surface/profile_surface.dart';
import 'package:catch_consumer_app/public_profile/public_profile_controller.dart';
import 'package:catch_consumer_app/public_profile/public_profile_screen_state.dart';
import 'package:catch_consumer_app/public_profile/public_profile_screen_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_safety/parts/block_user_dialog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen({
    super.key,
    required this.uid,
    this.initialProfile,
    this.sharedRunTitle,
  });

  final String uid;
  final PublicProfile? initialProfile;
  final String? sharedRunTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenState = ref.watch(
      publicProfileScreenStateProvider(
        PublicProfileScreenStateArgs(
          uid: uid,
          initialProfile: initialProfile,
          sharedRunTitle: sharedRunTitle,
        ),
      ),
    );
    final profile = screenState.profile;

    Future<void> confirmBlock(PublicProfile profile) async {
      final confirmed = await showBlockUserDialog(
        context: context,
        name: profile.name,
      );
      if (confirmed != true) return;
      if (!context.mounted) return;

      try {
        await PublicProfileController.blockUserMutation.run(ref, (tx) async {
          await tx
              .get(publicProfileControllerProvider.notifier)
              .blockUser(targetUserId: profile.uid);
        });
      } catch (_) {
        return;
      }
    }

    Future<void> report(PublicProfile profile) async {
      final reason = await showCatchBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: PublicProfileReportSheet(
            profileName: profile.name,
            onReasonSelected: (reason) => Navigator.of(context).pop(reason),
          ),
        ),
      );
      if (reason == null) return;
      if (!context.mounted) return;

      try {
        await PublicProfileController.reportUserMutation.run(ref, (tx) async {
          await tx
              .get(publicProfileControllerProvider.notifier)
              .reportUser(targetUserId: profile.uid, reasonCode: reason);
        });
      } catch (_) {
        return;
      }
    }

    ref.listen(PublicProfileController.blockUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        if (profile != null) {
          showCatchNotice(
            context,
            context.l10n
                .publicProfilePublicProfileScreenVisiblecopyNameHasBeenBlocked(
                  name: profile.name,
                ),
          );
        }
        Navigator.of(context).maybePop();
      }
    });

    ref.listen(PublicProfileController.reportUserMutation, (previous, current) {
      if (previous?.isPending == true && current.isSuccess) {
        showCatchNotice(
          context,
          context
              .l10n
              .publicProfilePublicProfileScreenVisiblecopyReportSubmitted,
        );
      }
    });

    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        PublicProfileController.blockUserMutation,
        PublicProfileController.reportUserMutation,
      ],
    );
    final safety = screenState.enableSafetyActions && profile != null;
    return CatchRoot(
      // The profile scrolls in its own pane, as it does in a card, and every
      // other state is put in one, so the pane is the page's one scroll.
      child: CatchScreen.fixed(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: screenState.title(context.l10n),
          back: const CatchTopBarBack(),
          action: screenState.showSafetyActions
              ? CatchTopBarAction(
                  label:
                      context.l10n.publicProfilePublicProfileScreenLabelReport,
                  onPressed: safety ? () => report(profile) : null,
                )
              : null,
          actions: [
            if (screenState.showSafetyActions)
              CatchIconAction.toolbar(
                key: const ValueKey<String>('public-profile-block'),
                tooltip:
                    context.l10n.publicProfilePublicProfileScreenLabelBlock,
                icon: CatchIcons.block,
                onPressed: safety ? () => confirmBlock(profile) : null,
              ),
          ],
        ),
        body: PublicProfileScreenBody(
          state: screenState,
          onRetry:
              screenState.retryIntent == PublicProfileRetryIntent.reloadProfile
              ? () =>
                    ref.invalidate(watchPublicProfileProvider(screenState.uid))
              : null,
        ),
      ),
    );
  }
}

class PublicProfileScreenBody extends StatelessWidget {
  const PublicProfileScreenBody({super.key, required this.state, this.onRetry});

  final PublicProfileScreenState state;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    switch (state.status) {
      case PublicProfileRouteStatus.loading:
        return const ProfileSurfaceSkeleton();
      case PublicProfileRouteStatus.error:
        return CatchPane(
          child: CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.profile,
            onRetry: onRetry,
          ),
        );
      case PublicProfileRouteStatus.unavailable:
        return CatchPane(
          child: CatchEmptyState(
            icon: CatchIcons.personRemoved,
            title: context
                .l10n
                .publicProfilePublicProfileScreenTitleProfileUnavailable,
            message: context
                .l10n
                .publicProfilePublicProfileScreenMessageThisProfileIsNo,
          ),
        );
      case PublicProfileRouteStatus.ready:
        return PublicProfileBody(
          profile: state.profile!,
          viewerProfile: state.viewerProfileForSurface,
          sharedRunTitle: state.sharedRunTitle,
        );
    }
  }
}

class PublicProfileBody extends StatelessWidget {
  const PublicProfileBody({
    super.key,
    required this.profile,
    this.viewerProfile,
    this.sharedRunTitle,
  });

  final PublicProfile profile;
  final UserProfile? viewerProfile;
  final String? sharedRunTitle;

  @override
  Widget build(BuildContext context) {
    return ProfileSurface(
      profile: profile,
      mode: ProfileSurfaceMode.publicProfile,
      viewerProfile: viewerProfile?.uid == profile.uid ? null : viewerProfile,
      sharedRunTitle: sharedRunTitle,
    );
  }
}

class PublicProfileReportSheet extends StatelessWidget {
  const PublicProfileReportSheet({
    super.key,
    required this.profileName,
    required this.onReasonSelected,
  });

  final String profileName;
  final ValueChanged<String> onReasonSelected;

  @override
  Widget build(BuildContext context) {
    return CatchSheet(
      title: context.l10n
          .publicProfilePublicProfileScreenTitleReportProfilename(
            profileName: profileName,
          ),
      padding: CatchInsets.contentBlock,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PublicProfileReportReasonTile(
            label: context
                .l10n
                .publicProfilePublicProfileScreenLabelHarassmentOrAbuse,
            value: context
                .l10n
                .publicProfilePublicProfileScreenVisiblecopyHarassmentOrAbuse,
            onSelected: onReasonSelected,
          ),
          PublicProfileReportReasonTile(
            label: context
                .l10n
                .publicProfilePublicProfileScreenLabelFakeOrMisleadingProfile,
            value: context
                .l10n
                .publicProfilePublicProfileScreenVisiblecopyFakeOrMisleadingProfile,
            onSelected: onReasonSelected,
          ),
          PublicProfileReportReasonTile(
            label: context
                .l10n
                .publicProfilePublicProfileScreenLabelInappropriateContent,
            value: context
                .l10n
                .publicProfilePublicProfileScreenVisiblecopyInappropriateContent,
            onSelected: onReasonSelected,
          ),
          PublicProfileReportReasonTile(
            label: context
                .l10n
                .publicProfilePublicProfileScreenLabelOtherSafetyConcern,
            value:
                context.l10n.publicProfilePublicProfileScreenVisiblecopyOther,
            onSelected: onReasonSelected,
          ),
        ],
      ),
    );
  }
}

class PublicProfileReportReasonTile extends StatelessWidget {
  const PublicProfileReportReasonTile({
    super.key,
    required this.label,
    required this.value,
    required this.onSelected,
  });

  final String label;
  final String value;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return CatchFieldLanes.single(
      child: CatchField.nav(
        copy: catchFieldCopy(context.l10n),
        title: label,
        icon: CatchIcons.flag,
        onTap: () => onSelected(value),
      ),
    );
  }
}
