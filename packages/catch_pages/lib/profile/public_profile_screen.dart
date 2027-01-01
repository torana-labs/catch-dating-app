import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/profile/profile_surface/profile_surface.dart';
import 'package:catch_pages/profile/public_profile_controller.dart';
import 'package:catch_pages/profile/public_profile_screen_state.dart';
import 'package:catch_pages/profile/public_profile_screen_view_model.dart';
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

class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.uid,
    this.initialProfile,
    this.sharedRunTitle,
    this.onEditOwn,
  });

  final String uid;
  final PublicProfile? initialProfile;
  final String? sharedRunTitle;

  /// Opens profile editing from the viewer's own profile; null where the app
  /// has no such page.
  final VoidCallback? onEditOwn;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  final _headerKey = GlobalKey();
  final _bodyKey = GlobalKey();

  /// Whether the photo card, which names the person, has scrolled away.
  bool _headerPassed = false;

  bool _onScroll(ScrollNotification notification) {
    final header = _headerKey.currentContext?.findRenderObject();
    final body = _bodyKey.currentContext?.findRenderObject();
    if (header is! RenderBox || body is! RenderBox) return false;
    final bottom = header.localToGlobal(
      Offset(0, header.size.height),
      ancestor: body,
    );
    final passed = bottom.dy <= 0;
    if (passed != _headerPassed) setState(() => _headerPassed = passed);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final screenState = ref.watch(
      publicProfileScreenStateProvider(
        PublicProfileScreenStateArgs(
          uid: widget.uid,
          initialProfile: widget.initialProfile,
          sharedRunTitle: widget.sharedRunTitle,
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
          // Beside the card the bar would only say the name again.
          title:
              screenState.title(context.l10n) ??
              (_headerPassed ? profile?.name : null),
          back: const CatchTopBarBack(),
          action: screenState.isOwn && widget.onEditOwn != null
              ? CatchTopBarAction(
                  label: context.l10n.publicProfileOwnEdit,
                  onPressed: widget.onEditOwn,
                )
              : screenState.showSafetyActions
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
        body: NotificationListener<ScrollNotification>(
          key: _bodyKey,
          onNotification: _onScroll,
          child: PublicProfileScreenBody(
            state: screenState,
            headerKey: _headerKey,
            onBack: () => unawaited(Navigator.of(context).maybePop()),
            onRetry:
                screenState.retryIntent ==
                    PublicProfileRetryIntent.reloadProfile
                ? () => ref.invalidate(
                    watchPublicProfileProvider(screenState.uid),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class PublicProfileScreenBody extends StatelessWidget {
  const PublicProfileScreenBody({
    super.key,
    required this.state,
    this.headerKey,
    this.onRetry,
    this.onBack,
  });

  final PublicProfileScreenState state;
  final Key? headerKey;
  final VoidCallback? onRetry;

  /// Leaves a profile that is gone.
  final VoidCallback? onBack;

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
            icon: CatchIcons.noResults,
            title: context
                .l10n
                .publicProfilePublicProfileScreenTitleProfileUnavailable,
            actions: [
              CatchButton(
                label: context.l10n.publicProfileGoBack,
                onPressed: onBack,
              ),
            ],
          ),
        );
      case PublicProfileRouteStatus.ready:
        return PublicProfileBody(
          profile: state.profile!,
          headerKey: headerKey,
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
    this.headerKey,
    this.viewerProfile,
    this.sharedRunTitle,
  });

  final PublicProfile profile;
  final Key? headerKey;
  final UserProfile? viewerProfile;
  final String? sharedRunTitle;

  @override
  Widget build(BuildContext context) {
    return ProfileSurface(
      profile: profile,
      mode: ProfileSurfaceMode.publicProfile,
      headerKey: headerKey,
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
